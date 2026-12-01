extends RefCounted

static func matte(root: Node3D, roughness: float, specular: float, cache: Dictionary) -> void:
	for mesh_node: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mesh_node.mesh == null: continue
		if mesh_node.material_override != null:
			mesh_node.material_override = _finish(mesh_node.material_override, roughness, specular, cache)
		else:
			for index in mesh_node.mesh.get_surface_count():
				var original := mesh_node.get_active_material(index)
				var finish := _finish(original, roughness, specular, cache)
				if finish != original: mesh_node.set_surface_override_material(index, finish)

static func _finish(original: Material, roughness: float, specular: float, cache: Dictionary) -> Material:
	if not original is StandardMaterial3D or original.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return original
	if not cache.has(original):
		var finish := original.duplicate() as StandardMaterial3D
		finish.roughness = maxf(roughness, original.roughness)
		finish.metallic_specular = minf(specular, original.metallic_specular)
		cache[original] = finish
	return cache[original]
