extends SceneTree

const RaySource := preload("res://rt_terrain.gd")

func _initialize() -> void:
	call_deferred("_compile")

func _compile() -> void:
	var device := RenderingServer.create_local_rendering_device()
	if device == null or not device.has_feature(RenderingDevice.SUPPORTS_RAYTRACING_PIPELINE):
		printerr("Compile the ray stages on a Vulkan device that supports hardware ray tracing.")
		quit(1)
		return
	var status := 0
	for stage: Array in [
		["generation", RenderingDevice.SHADER_STAGE_RAYGEN, RaySource.RAYGEN],
		["miss", RenderingDevice.SHADER_STAGE_MISS, RaySource.MISS],
		["hit", RenderingDevice.SHADER_STAGE_CLOSEST_HIT, RaySource.HIT],
	]:
		var source := RDShaderSource.new()
		source.set_stage_source(stage[1], stage[2])
		var program := device.shader_compile_spirv_from_source(source)
		var error := program.get_stage_compile_error(stage[1])
		if not error.is_empty():
			printerr(error)
			status = 1
		elif ResourceSaver.save(program, "res://assets/arena/ray-%s.res" % stage[0]) != OK:
			printerr("Could not save the " + stage[0] + " ray shader")
			status = 1
	device.free()
	quit(status)
