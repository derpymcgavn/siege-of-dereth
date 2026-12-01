extends SceneTree

const DIR := "res://assets/arena/"
const SIZE := 72
const RIGS := ["elysa", "gaerlan", "rebel", "guard", "archer", "scout", "vanguard", "ice-golem", "granite", "harbinger"]

const RAYGEN := """#version 460
#extension GL_EXT_ray_tracing : require
layout(set = 0, binding = 0) uniform accelerationStructureEXT cast_geometry;
layout(set = 0, binding = 1, std430) buffer ShadowMap { float shadow[]; };
layout(location = 0) rayPayloadEXT float hit_distance;
const float radius = 1.25;
void main() {
    vec2 uv = (vec2(gl_LaunchIDEXT.xy) + 0.5) / vec2(gl_LaunchSizeEXT.xy);
    vec2 p = (uv * 2.0 - 1.0) * radius;
    float occlusion = 0.0;
    const int samples = 24;
    for (int i = 0; i < samples; i++) {
        float r = sqrt((float(i) + 0.5) / float(samples)) * 0.90;
        float theta = float(i) * 2.39996323;
        vec3 dir = vec3(cos(theta) * r, sqrt(1.0 - r*r), sin(theta) * r);
        hit_distance = 3.0;
        traceRayEXT(cast_geometry, gl_RayFlagsOpaqueEXT, 0xff, 0, 0, 0, vec3(p.x, 0.02, p.y), 0.01, dir, 2.5, 0);
        occlusion += exp(-hit_distance * 1.15) * (hit_distance < 2.5 ? 1.0 : 0.0);
    }
    float edge = 1.0 - smoothstep(0.72, 1.0, max(abs(uv.x * 2.0 - 1.0), abs(uv.y * 2.0 - 1.0)));
    shadow[gl_LaunchIDEXT.y * gl_LaunchSizeEXT.x + gl_LaunchIDEXT.x] = occlusion * edge / float(samples);
}
"""
const MISS := """#version 460
#extension GL_EXT_ray_tracing : require
layout(location = 0) rayPayloadInEXT float hit_distance;
void main() { hit_distance = 3.0; }
"""
const CLOSEST := """#version 460
#extension GL_EXT_ray_tracing : require
layout(location = 0) rayPayloadInEXT float hit_distance;
hitAttributeEXT vec2 barycentric;
void main() { hit_distance = gl_HitTEXT; }
"""

var device: RenderingDevice
var raygen: RDPipelineShader
var miss: RDPipelineShader
var closest: RDPipelineShader
var pipeline: RID
var table: RID
var hit_range := -1

func _initialize() -> void:
	call_deferred("_bake")

func _bake() -> void:
	device = RenderingServer.create_local_rendering_device()
	if device == null or not device.has_feature(RenderingDevice.SUPPORTS_RAYTRACING_PIPELINE):
		printerr("Vulkan hardware ray tracing is unavailable on the current rendering device.")
		quit(1)
		return
	raygen = _shader(RenderingDevice.SHADER_STAGE_RAYGEN, RAYGEN)
	miss = _shader(RenderingDevice.SHADER_STAGE_MISS, MISS)
	closest = _shader(RenderingDevice.SHADER_STAGE_CLOSEST_HIT, CLOSEST)
	if not raygen.shader.is_valid() or not miss.shader.is_valid() or not closest.shader.is_valid():
		quit(1)
		return
	var hit := RDHitGroup.new()
	hit.closest_hit_shader = closest
	pipeline = device.raytracing_pipeline_create([raygen], [miss], [hit], 1)
	if not pipeline.is_valid():
		quit(1)
		return
	table = device.hit_sbt_create(pipeline, 1)
	hit_range = device.hit_sbt_range_alloc(table, 1)
	device.hit_sbt_range_update(table, hit_range, 0, PackedInt32Array([0]))
	var status := 0
	for name_text: String in RIGS:
		if not _render_shadow(name_text): status = 1
	device.hit_sbt_range_free(table, hit_range)
	for rid: RID in [table, pipeline, closest.shader, miss.shader, raygen.shader]:
		device.free_rid(rid)
	device.free()
	quit(status)

func _shader(stage: RenderingDevice.ShaderStage, source: String) -> RDPipelineShader:
	var input := RDShaderSource.new()
	input.set_stage_source(stage, source)
	var spirv := device.shader_compile_spirv_from_source(input)
	var shader := RDPipelineShader.new()
	var message := spirv.get_stage_compile_error(stage)
	if message.is_empty(): shader.shader = device.shader_create_from_spirv(spirv, "DAT contact shadows")
	else: printerr(message)
	return shader

func _render_shadow(name_text: String) -> bool:
	var packed := load(DIR + name_text + ".res") as PackedScene
	var actor := packed.instantiate() as Node3D
	var vertices := PackedFloat32Array()
	var size_scale := 1.60 / float(actor.get_meta("height"))
	for child: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
		var local := Transform3D.IDENTITY
		var node: Node3D = child
		while node != actor:
			local = node.transform * local
			node = node.get_parent_node_3d()
		for surface in child.mesh.get_surface_count():
			var arrays := child.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var order: Variant = arrays[Mesh.ARRAY_INDEX]
			if order == null: order = range(points.size())
			for j: int in order:
				var p := (local * points[j]) * size_scale
				vertices.append_array([p.x, p.y, p.z])
	actor.free()
	if vertices.is_empty(): return false
	var bytes := vertices.to_byte_array()
	var bits: int = RenderingDevice.BUFFER_CREATION_ACCELERATION_STRUCTURE_BUILD_INPUT_READ_ONLY_BIT | RenderingDevice.BUFFER_CREATION_DEVICE_ADDRESS_BIT
	var data := device.vertex_buffer_create(bytes.size(), bytes, bits)
	var geometry := RDAccelerationStructureGeometry.new()
	geometry.flags = RenderingDevice.ACCELERATION_STRUCTURE_GEOMETRY_OPAQUE_BIT
	geometry.vertex_buffer = data
	geometry.vertex_stride = 12
	geometry.vertex_format = RenderingDevice.DATA_FORMAT_R32G32B32_SFLOAT
	geometry.vertex_count = vertices.size() / 3
	var blas := device.blas_create([geometry], 0)
	if not blas.is_valid() or device.blas_build(blas) != OK: return false
	var tlas := device.tlas_create(1, 0)
	var instance := RDAccelerationStructureInstance.new()
	instance.blas = blas
	instance.hit_sbt_range = hit_range
	if device.tlas_build(tlas, [instance]) != OK: return false
	var buffer := device.storage_buffer_create(SIZE * SIZE * 4)
	var input := RDUniform.new()
	input.uniform_type = RenderingDevice.UNIFORM_TYPE_ACCELERATION_STRUCTURE
	input.binding = 0
	input.add_id(tlas)
	var result := RDUniform.new()
	result.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	result.binding = 1
	result.add_id(buffer)
	var uniforms := device.uniform_set_create([input, result], raygen.shader, 0)
	var commands := device.raytracing_list_begin()
	device.raytracing_list_bind_raytracing_pipeline(commands, pipeline)
	device.raytracing_list_bind_uniform_set(commands, uniforms, 0)
	device.raytracing_list_trace_rays(commands, 0, table, SIZE, SIZE, 1)
	device.raytracing_list_end()
	device.submit()
	device.sync()
	var occlusion := device.buffer_get_data(buffer).to_float32_array()
	for rid: RID in [uniforms, buffer, tlas, blas, data]: device.free_rid(rid)
	var map := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var dark_pixels := 0
	for y in SIZE:
		for x in SIZE:
			var alpha := minf(.68, maxf(0.0, occlusion[y * SIZE + x]) * .85)
			if alpha > .08: dark_pixels += 1
			map.set_pixel(x, y, Color(.053, .063, .038, alpha))
	if dark_pixels < 8:
		printerr("No geometry hit for " + name_text)
		return false
	print("Vulkan hardware rays · ", name_text, " · ", geometry.vertex_count / 3, " triangles · ", dark_pixels, " occluded texels")
	return map.save_png(DIR + "contact-" + name_text + ".png") == OK
