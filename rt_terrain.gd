extends RefCounted

const WIDTH := 192
const HEIGHT := 128
const INSTANCE_LIMIT := 768
const RECEIVER := preload("res://rt_ground.gdshader")

const RAYGEN := """#version 460
#extension GL_EXT_ray_tracing : require
layout(set=0, binding=0) uniform accelerationStructureEXT scene;
layout(set=0, binding=1, rgba8) writeonly uniform image2D shadow_map;
layout(set=0, binding=2, rgba16f) writeonly uniform image2D reflection_map;
layout(set=0, binding=3, std430) readonly buffer Ground { vec4 ground[]; };
layout(set=0, binding=4, std430) readonly buffer Materials { vec4 materials[]; };
layout(set=0, binding=5, std430) readonly buffer Frame {
    vec4 eye;
    vec4 sun;
    vec4 bounds;
    vec4 spell_position[2];
    vec4 spell_color[2];
} frame;
layout(location=0) rayPayloadEXT vec2 hit;

vec2 trace_scene(vec3 p, vec3 d, float distance_limit, uint mask) {
    hit = vec2(-1.0);
    traceRayEXT(scene, gl_RayFlagsOpaqueEXT, mask, 0, 0, 0, p, 0.04, d, distance_limit, 0);
    return hit;
}

void main() {
    ivec2 out_pixel = ivec2(gl_LaunchIDEXT.xy);
    vec2 uv = (vec2(gl_LaunchIDEXT.xy) + 0.5) / vec2(gl_LaunchSizeEXT.xy);
    vec2 xz = frame.bounds.xy + uv * frame.bounds.zw;
    vec4 cell = ground[gl_LaunchIDEXT.y * gl_LaunchSizeEXT.x + gl_LaunchIDEXT.x];
    vec3 n = normalize(cell.yzw);
    vec3 point = vec3(xz.x, cell.x, xz.y) + n * 0.045;
    vec3 tangent = normalize(cross(n, vec3(0.0, 0.0, 1.0)));
    vec3 bitangent = cross(n, tangent);
    vec3 sunlight = normalize(frame.sun.xyz);
    vec3 refl = normalize(reflect(normalize(point - frame.eye.xyz), n));
    float shadow_sum = 0.0;
    vec3 reflect_color = vec3(0.0);
    float reflect_weight = 0.0;
    for (int i = 0; i < 5; ++i) {
        float angle = float(i) * 2.39996323;
        vec3 tap = cos(angle) * tangent + sin(angle) * bitangent;
        float spread = float(i) / 4.0;
        vec2 shade = trace_scene(point, normalize(sunlight + tap * spread * 0.095), 9.0, 1u);
        if (shade.x >= 0.0) shadow_sum += mix(0.95, 0.4, clamp(shade.x / 8.0, 0.0, 1.0));
        vec2 mirror = trace_scene(point, normalize(refl + tap * spread * 0.073), 11.0, 3u);
        if (mirror.x >= 0.0) {
            vec4 color = materials[int(mirror.y)];
            float fade = exp(-mirror.x * 0.13);
            reflect_color += color.rgb * fade;
            reflect_weight += fade * color.a;
        }
    }
    vec3 reflected = reflect_color / 5.0;
    float alpha = reflect_weight / 5.0 * (0.2 + 0.45 * pow(1.0 - max(0.0, dot(n, normalize(frame.eye.xyz - point))), 2.0));
    for (int i = 0; i < 2; ++i) {
        vec4 light = frame.spell_position[i];
        if (light.w <= 0.0) continue;
        vec3 delta = light.xyz - point;
        float d = length(delta);
        if (d < 0.16 || d > 4.2) continue;
        vec3 dir = delta / d;
        vec2 blocked = trace_scene(point, dir, max(.05, d - 0.08), 1u);
        if (blocked.x >= 0.0) continue;
        float glow = light.w * pow(1.0 - d / 4.2, 2.0) * max(0.0, dot(dir, n)) * 0.32;
        reflected += frame.spell_color[i].rgb * glow;
        alpha += glow * 0.40;
    }
    imageStore(shadow_map, out_pixel, vec4(shadow_sum / 5.0, 0.0, 0.0, 1.0));
    imageStore(reflection_map, out_pixel, vec4(reflected, clamp(alpha, 0.0, 1.0)));
}
"""
const MISS := """#version 460
#extension GL_EXT_ray_tracing : require
layout(location=0) rayPayloadInEXT vec2 hit;
void main() { hit = vec2(-1.0); }
"""
const HIT := """#version 460
#extension GL_EXT_ray_tracing : require
layout(location=0) rayPayloadInEXT vec2 hit;
hitAttributeEXT vec2 hit_coord;
void main() { hit = vec2(gl_HitTEXT, float(gl_InstanceCustomIndexEXT)); }
"""

var surface: MeshInstance3D
var mask_texture: Texture2DRD
var fill_texture: Texture2DRD
var spell_mesh := SphereMesh.new()
var spell_triangles := PackedByteArray()
var supported := false
var enabled := true
var frames_rendered := 0
var meshes := {}
var next_update := 0.0
var request_pending := false
var disposed := false
var bounds: Rect2

# RenderingDevice resources below are accessed on the render thread.
var device: RenderingDevice
var pipeline: RID
var table: RID
var hit_range: int
var tlas: RID
var color_buffer: RID
var frame_buffer: RID
var storage: RID
var shading: RID
var uniforms: RID
var rids: Array[RID] = []
var acceleration := {}

func prepare(stage: Node3D, height_at: Callable, receiver_bounds: Rect2) -> void:
	bounds = receiver_bounds
	spell_mesh.radial_segments = 6
	spell_mesh.rings = 3
	spell_triangles = _vertices(spell_mesh)
	var height_data := PackedFloat32Array()
	for y in HEIGHT:
		for x in WIDTH:
			var at := bounds.position + (Vector2(x, y) + Vector2(.5, .5)) / Vector2(WIDTH, HEIGHT) * bounds.size
			var base: float = height_at.call(at.x, at.y)
			var dx: float = height_at.call(at.x + .11, at.y) - height_at.call(at.x - .11, at.y)
			var dz: float = height_at.call(at.x, at.y + .11) - height_at.call(at.x, at.y - .11)
			var normal := Vector3(-dx, .22, -dz).normalized()
			height_data.append_array([base, normal.x, normal.y, normal.z])
	surface = MeshInstance3D.new()
	surface.name = "RayTracedTerrain"
	surface.layers = 4
	surface.mesh = _receiver_mesh(height_at)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.hide()
	stage.add_child(surface)
	RenderingServer.call_on_render_thread(_initialize_gpu.bind(height_data.to_byte_array()))

func _receiver_mesh(height_at: Callable) -> ArrayMesh:
	const COLUMNS := 64
	const ROWS := 48
	var positions := PackedVector3Array()
	var coords := PackedVector2Array()
	var indices := PackedInt32Array()
	for y in ROWS + 1:
		for x in COLUMNS + 1:
			var uv := Vector2(float(x) / COLUMNS, float(y) / ROWS)
			var at := bounds.position + uv * bounds.size
			positions.append(Vector3(at.x, height_at.call(at.x, at.y) + .046, at.y))
			coords.append(uv)
			if x >= COLUMNS or y >= ROWS: continue
			var corner := y * (COLUMNS + 1) + x
			var down := corner + COLUMNS + 1
			indices.append_array([corner, corner + 1, down, corner + 1, down + 1, down])
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = positions
	data[Mesh.ARRAY_TEX_UV] = coords
	data[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return result

func update(delta: float, actors: Node3D, effects: Node3D, camera: Camera3D, sun: DirectionalLight3D) -> void:
	if not supported or not enabled: return
	next_update -= delta
	if next_update > 0.0 or request_pending: return
	next_update = maxf(0.0, next_update + 1.0 / 30.0)
	var geometry: Array[Dictionary] = []
	for part: MeshInstance3D in actors.find_children("*", "MeshInstance3D", true, false):
		if not part.is_visible_in_tree() or part.mesh == null or part.name == "RayContactShadow": continue
		var material := part.get_active_material(0) as StandardMaterial3D
		if material == null or material.blend_mode == BaseMaterial3D.BLEND_MODE_ADD: continue
		_record(geometry, part.mesh, part.global_transform, material)
	var lights: Array[Dictionary] = []
	for effect: Node3D in effects.get_children():
		if effect is OmniLight3D and effect.light_energy > .04:
			lights.append({"position": effect.global_position, "energy": effect.light_energy, "color": effect.light_color})
		if not effect.has_meta("reflective_spell"): continue
		var color: Color = effect.get_meta("reflective_spell")
		lights.append({"position": effect.global_position, "energy": 2.1, "color": color})
		var id := spell_mesh.get_instance_id()
		var size := Vector3.ONE * .60
		var transform := Transform3D(Basis.from_scale(size), effect.global_position)
		geometry.append({"mesh": id, "vertices": spell_triangles, "transform": transform, "color": Color(color.r * 2.2, color.g * 2.2, color.b * 2.2, 1.9), "mask": 2})
	if geometry.is_empty(): return
	lights.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.energy > b.energy)
	var eye := camera.global_position
	var sun_dir := sun.global_basis.z
	var parameters := PackedFloat32Array([eye.x, eye.y, eye.z, 0.0, sun_dir.x, sun_dir.y, sun_dir.z, 0.0,
		bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y])
	for i in 2:
		if i < lights.size():
			var point: Vector3 = lights[i].position
			parameters.append_array([point.x, point.y, point.z, minf(lights[i].energy, 4.0)])
		else: parameters.append_array([0.0, 0.0, 0.0, 0.0])
	for i in 2:
		var color: Color = lights[i].color.srgb_to_linear() if i < lights.size() else Color.BLACK
		parameters.append_array([color.r, color.g, color.b, 0.0])
	request_pending = true
	RenderingServer.call_on_render_thread(_dispatch.bind(geometry, parameters.to_byte_array()))

func _record(output: Array[Dictionary], source: Mesh, transform: Transform3D, material: StandardMaterial3D) -> void:
	if output.size() >= INSTANCE_LIMIT - 8 or absf(transform.basis.determinant()) < .00001: return
	var id := source.get_instance_id()
	if not meshes.has(id):
		var color := material.albedo_color
		if material.albedo_texture != null:
			var image := material.albedo_texture.get_image()
			if image != null and not image.is_empty():
				if image.is_compressed(): image.decompress()
				if not image.is_compressed():
					var total := Color(0.0, 0.0, 0.0, 0.0)
					var count := 0
					for y in [0.23, 0.48, 0.73]:
						for x in [0.21, 0.49, 0.79]:
							var pixel := image.get_pixel(int(image.get_width() * x), int(image.get_height() * y))
							if pixel.a >= .30:
								total += pixel
								count += 1
					if count > 0: color *= total / float(count)
		meshes[id] = {"mesh": id, "vertices": _vertices(source), "color": Color(color.r * .8, color.g * .8, color.b * .8, .94), "mask": 1}
	var part: Dictionary = meshes[id].duplicate()
	if part.vertices.is_empty(): return
	part.transform = transform
	output.append(part)

func _vertices(source: Mesh) -> PackedByteArray:
	var triangles := PackedFloat32Array()
	for index in source.get_surface_count():
		var arrays := source.surface_get_arrays(index)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: Variant = arrays[Mesh.ARRAY_INDEX]
		if indices == null or indices.is_empty(): indices = range(points.size())
		for index_value: int in indices:
			var p := points[index_value]
			triangles.append_array([p.x, p.y, p.z])
	return triangles.to_byte_array()

func _initialize_gpu(height_data: PackedByteArray) -> void:
	if disposed: return
	device = RenderingServer.get_rendering_device()
	if device == null or not device.has_feature(RenderingDevice.SUPPORTS_RAYTRACING_PIPELINE): return
	var ray := _shader("generation")
	var miss := _shader("miss")
	var closest := _shader("hit")
	if not ray.shader.is_valid() or not miss.shader.is_valid() or not closest.shader.is_valid(): return
	var group := RDHitGroup.new()
	group.closest_hit_shader = closest
	pipeline = _remember(device.raytracing_pipeline_create([ray], [miss], [group], 1))
	if not pipeline.is_valid(): return
	table = _remember(device.hit_sbt_create(pipeline, 1))
	hit_range = device.hit_sbt_range_alloc(table, 1)
	if hit_range < 0 or device.hit_sbt_range_update(table, hit_range, 0, PackedInt32Array([0])) != OK: return
	tlas = _remember(device.tlas_create(INSTANCE_LIMIT, RenderingDevice.ACCELERATION_STRUCTURE_PREFER_FAST_BUILD_BIT))
	storage = _make_texture(RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM)
	shading = _make_texture(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT)
	var positions := _remember(device.storage_buffer_create(height_data.size(), height_data))
	color_buffer = _remember(device.storage_buffer_create(INSTANCE_LIMIT * 16))
	frame_buffer = _remember(device.storage_buffer_create(7 * 16))
	uniforms = _remember(device.uniform_set_create([
		_binding(RenderingDevice.UNIFORM_TYPE_ACCELERATION_STRUCTURE, 0, tlas),
		_binding(RenderingDevice.UNIFORM_TYPE_IMAGE, 1, storage),
		_binding(RenderingDevice.UNIFORM_TYPE_IMAGE, 2, shading),
		_binding(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 3, positions),
		_binding(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 4, color_buffer),
		_binding(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 5, frame_buffer),
	], ray.shader, 0))
	if uniforms.is_valid(): _textures_ready.call_deferred()

func _binding(kind: RenderingDevice.UniformType, index: int, target: RID) -> RDUniform:
	var uniform := RDUniform.new()
	uniform.uniform_type = kind
	uniform.binding = index
	uniform.add_id(target)
	return uniform

func _make_texture(format: RenderingDevice.DataFormat) -> RID:
	var description := RDTextureFormat.new()
	description.width = WIDTH
	description.height = HEIGHT
	description.format = format
	description.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	return _remember(device.texture_create(description, RDTextureView.new()))

func _textures_ready() -> void:
	if disposed or not is_instance_valid(surface): return
	mask_texture = Texture2DRD.new()
	mask_texture.texture_rd_rid = storage
	fill_texture = Texture2DRD.new()
	fill_texture.texture_rd_rid = shading
	var material := ShaderMaterial.new()
	material.shader = RECEIVER
	material.set_shader_parameter("sun_visibility", mask_texture)
	material.set_shader_parameter("bounced_light", fill_texture)
	surface.material_override = material
	supported = true

func _shader(stage: String) -> RDPipelineShader:
	var path := "res://assets/arena/ray-%s.res" % stage
	var spirv := load(path) as RDShaderSPIRV
	var shader := RDPipelineShader.new()
	if spirv != null:
		shader.shader = _remember(device.shader_create_from_spirv(spirv, "Dereth arena rays"))
	return shader

func _remember(rid: RID) -> RID:
	if rid.is_valid(): rids.append(rid)
	return rid

func _blas(record: Dictionary) -> RID:
	var key: int = record.mesh
	if acceleration.has(key): return acceleration[key]
	var bytes: PackedByteArray = record.vertices
	var flags: int = RenderingDevice.BUFFER_CREATION_ACCELERATION_STRUCTURE_BUILD_INPUT_READ_ONLY_BIT | RenderingDevice.BUFFER_CREATION_DEVICE_ADDRESS_BIT
	var shape := RDAccelerationStructureGeometry.new()
	shape.flags = RenderingDevice.ACCELERATION_STRUCTURE_GEOMETRY_OPAQUE_BIT
	shape.vertex_buffer = _remember(device.vertex_buffer_create(bytes.size(), bytes, flags))
	shape.vertex_stride = 12
	shape.vertex_format = RenderingDevice.DATA_FORMAT_R32G32B32_SFLOAT
	shape.vertex_count = int(float(bytes.size()) / 12.0)
	var mesh := _remember(device.blas_create([shape], RenderingDevice.ACCELERATION_STRUCTURE_PREFER_FAST_TRACE_BIT))
	if mesh.is_valid() and device.blas_build(mesh) == OK: acceleration[key] = mesh
	return acceleration.get(key, RID())

func _dispatch(geometry: Array[Dictionary], parameters: PackedByteArray) -> void:
	if disposed: return
	var instances: Array[RDAccelerationStructureInstance] = []
	var colors := PackedFloat32Array()
	for object: Dictionary in geometry:
		var bottom := _blas(object)
		if not bottom.is_valid(): continue
		var instance := RDAccelerationStructureInstance.new()
		instance.blas = bottom
		instance.hit_sbt_range = hit_range
		instance.id = instances.size()
		instance.mask = object.mask
		instance.transform = object.transform
		instances.append(instance)
		var ink: Color = object.color
		colors.append_array([ink.r, ink.g, ink.b, ink.a])
	if instances.is_empty() or device.tlas_build(tlas, instances) != OK:
		_completed.call_deferred(false)
		return
	device.buffer_update(color_buffer, 0, colors.size() * 4, colors.to_byte_array())
	device.buffer_update(frame_buffer, 0, parameters.size(), parameters)
	var commands := device.raytracing_list_begin()
	device.raytracing_list_bind_raytracing_pipeline(commands, pipeline)
	device.raytracing_list_bind_uniform_set(commands, uniforms, 0)
	device.raytracing_list_trace_rays(commands, 0, table, WIDTH, HEIGHT, 1)
	device.raytracing_list_end()
	_completed.call_deferred(true)

func _completed(success: bool) -> void:
	request_pending = false
	if disposed: return
	if success: frames_rendered += 1
	if is_instance_valid(surface): surface.visible = enabled and frames_rendered > 0

func set_active(active: bool) -> void:
	enabled = active
	if is_instance_valid(surface): surface.visible = enabled and frames_rendered > 0

func release() -> void:
	if disposed: return
	disposed = true
	if is_instance_valid(surface): surface.material_override = null
	mask_texture = null
	fill_texture = null
	RenderingServer.call_on_render_thread(_free_gpu)

func _free_gpu() -> void:
	if device == null: return
	if uniforms.is_valid():
		device.free_rid(uniforms)
		rids.erase(uniforms)
	if tlas.is_valid():
		device.free_rid(tlas)
		rids.erase(tlas)
	if table.is_valid() and hit_range >= 0: device.hit_sbt_range_free(table, hit_range)
	rids.reverse()
	for rid: RID in rids: device.free_rid(rid)
	rids.clear()
