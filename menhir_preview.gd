extends Node3D

var particles: Array[Dictionary] = []

func _ready() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 71
	for emitter: Node3D in $Emitters.get_children():
		var data: Dictionary = emitter.get_meta("emitter")
		var mesh: ArrayMesh = emitter.get_meta("particle_mesh")
		var axis := Vector3(data.Offset[0], data.Offset[1], data.Offset[2]).normalized()
		var velocity := Vector3(data.A[0], data.A[1], data.A[2])
		for index in int(data.MaxParticles):
			var mote := MeshInstance3D.new()
			mote.mesh = mesh
			mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mote.material_override = mesh.surface_get_material(0).duplicate()
			emitter.add_child(mote)
			var direction := Vector3(random.randf_range(-1, 1), random.randf_range(-1, 1), random.randf_range(-1, 1))
			direction = (direction - axis * direction.dot(axis)).normalized()
			particles.append({
				"node": mote, "position": direction * random.randf_range(data.MinOffset, data.MaxOffset),
				"velocity": velocity * random.randf_range(data.MinA, data.MaxA),
				"lifespan": float(data.Lifespan) + random.randf_range(-data.LifespanRand, data.LifespanRand),
				"phase": index * float(data.Birthrate), "period": float(data.Birthrate) * int(data.MaxParticles),
				"scale_from": maxf(.1, float(data.StartScale) + random.randf_range(-data.ScaleRand, data.ScaleRand)),
				"scale_to": minf(10.0, float(data.FinalScale) + random.randf_range(-data.ScaleRand, data.ScaleRand)),
				"alpha_from": 1.0 - float(data.StartTrans), "alpha_to": 1.0 - float(data.FinalTrans),
				"faces_viewer": data.FacingMode == 2
			})

func preview(camera: Camera3D, time: float) -> void:
	var target: Vector3 = get_meta("camera_target")
	var offset: Vector3 = get_meta("camera_offset")
	camera.position = target + offset.rotated(Vector3.UP, .26 * sin(time * .6))
	camera.look_at(target)
	animate_ring(camera, time)

func animate_ring(camera: Camera3D, time: float, opacity := 1.0) -> void:
	for particle in particles:
		var age := fposmod(time + float(particle.phase), float(particle.period))
		var mote: MeshInstance3D = particle.node
		mote.visible = age < float(particle.lifespan)
		if mote.visible:
			var progress := age / float(particle.lifespan)
			mote.position = particle.position + particle.velocity * age
			mote.scale = Vector3.ONE * lerpf(particle.scale_from, particle.scale_to, progress)
			if particle.faces_viewer:
				mote.look_at(camera.global_position, Vector3.UP, true)
			mote.material_override.albedo_color.a = lerpf(particle.alpha_from, particle.alpha_to, progress) * opacity
