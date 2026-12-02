extends SubViewportContainer

const Face := preload("res://card_face.gd")
const CARD_BACK := preload("res://assets/siege-card-back.png")
const HEIGHT := 3.66
const DEPTH := .075
const FACE_PIXELS := Vector2i(768, 1072)
var mount: Node3D
var elapsed := 0.0
var flipped := false

func flip() -> void:
	flipped = not flipped

func build(key: String) -> Control:
	mouse_filter = MOUSE_FILTER_STOP
	stretch = true
	custom_minimum_size = Vector2(420, ceilf(420 / Face.RATIO))
	var render := SubViewport.new()
	render.name = "CardStand3D"
	render.own_world_3d = true
	render.transparent_bg = true
	render.msaa_3d = Viewport.MSAA_2X
	render.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(render)

	var canvas := SubViewport.new()
	canvas.name = "CardPrint"
	canvas.size = FACE_PIXELS
	canvas.disable_3d = true
	canvas.transparent_bg = true
	canvas.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	render.add_child(canvas)
	var print_face := Face.new()
	print_face.name = "InspectedCard"
	canvas.add_child(print_face)
	print_face.size = Vector2(FACE_PIXELS)
	print_face.configure(key, true)

	mount = Node3D.new()
	mount.rotation_degrees = Vector3(-7, 12, -3)
	render.add_child(mount)
	var width: float = HEIGHT * Face.RATIO
	var edge := StandardMaterial3D.new()
	edge.albedo_color = Color("#544237")
	edge.roughness = .82
	var layers := MeshInstance3D.new()
	layers.mesh = _card_edge(width)
	layers.material_override = edge
	mount.add_child(layers)

	var surface := MeshInstance3D.new()
	var card := QuadMesh.new()
	card.size = Vector2(width, HEIGHT)
	surface.mesh = card
	surface.position.z = DEPTH / 2.0 + .001
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.albedo_texture = canvas.get_texture()
	surface.material_override = ink
	mount.add_child(surface)
	var reverse := MeshInstance3D.new()
	reverse.mesh = card
	reverse.position.z = -DEPTH / 2.0 - .001
	reverse.rotation.y = PI
	var backing := StandardMaterial3D.new()
	backing.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	backing.albedo_texture = CARD_BACK
	reverse.material_override = backing
	mount.add_child(reverse)

	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-28, -35, 0)
	lamp.light_color = Color("#f9dfbd")
	lamp.light_energy = 1.30
	render.add_child(lamp)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 30.2
	camera.position.z = 7.75
	render.add_child(camera)
	return print_face

func _card_edge(width: float) -> ArrayMesh:
	var radius := width * .06
	var x := width * .488 - radius
	var y := HEIGHT * .491 - radius
	var outline: Array[Vector2] = []
	var corners := [Vector2(x, y), Vector2(-x, y), Vector2(-x, -y), Vector2(x, -y)]
	for corner in corners.size():
		for sample in 6:
			var angle := (float(corner) + sample / 5.0) * PI * .5
			outline.append(corners[corner] + Vector2.from_angle(angle) * radius)
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in outline.size():
		var start := outline[index]
		var end := outline[(index + 1) % outline.size()]
		var front_a := Vector3(start.x, start.y, DEPTH * .5)
		var front_b := Vector3(end.x, end.y, DEPTH * .5)
		var back_a := front_a - Vector3(0, 0, DEPTH)
		var back_b := front_b - Vector3(0, 0, DEPTH)
		var normal := Vector3(end.y - start.y, start.x - end.x, 0).normalized()
		for vertex: Vector3 in [back_a, front_a, back_b, back_b, front_a, front_b]:
			mesh.set_normal(normal)
			mesh.add_vertex(vertex)
	return mesh.commit()

func _process(delta: float) -> void:
	if not is_instance_valid(mount): return
	elapsed += delta
	var mouse := get_local_mouse_position()
	var aim := Vector2.ZERO
	if Rect2(Vector2.ZERO, size).has_point(mouse):
		aim = (mouse / size - Vector2(.5, .5)) * 2.0
	var yaw := (180.0 if flipped else 0.0) + 11.0 + aim.x * 16.0 + sin(elapsed * .85) * 3.0
	var target := Vector3(-6.0 - aim.y * 10.0, yaw, -2.6)
	mount.rotation_degrees = mount.rotation_degrees.lerp(target, 1.0 - exp(-delta * 8.0))
