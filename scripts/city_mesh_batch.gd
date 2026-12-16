extends RefCounted

# Merge static decoration by material; keep building roots so camera fading still works.
static func merge(parent: Node3D, meshes: Array[MeshInstance3D]) -> void:
	if meshes.is_empty():
		return
	var tools_by_material: Dictionary = {}
	var materials: Dictionary = {}
	for mesh in meshes:
		if mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue
		var material: Material = mesh.material_override
		if material == null:
			continue
		var id := material.get_instance_id()
		if not tools_by_material.has(id):
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools_by_material[id] = surface
			materials[id] = material
		var surface: SurfaceTool = tools_by_material[id]
		surface.append_from(mesh.mesh, 0, parent.global_transform.affine_inverse() * mesh.global_transform)
		var old_parent := mesh.get_parent()
		mesh.queue_free()
		if old_parent != parent and old_parent.get_class() == "Node3D" and old_parent.get_child_count() == 1:
			old_parent.queue_free()
	var combined := ArrayMesh.new()
	for id in tools_by_material:
		var surface: SurfaceTool = tools_by_material[id]
		surface.set_material(materials[id])
		surface.commit(combined)
	var instance := MeshInstance3D.new()
	instance.name = "BatchedDecoration"
	instance.mesh = combined
	parent.add_child(instance)


static func finish(world: Node3D) -> void:
	for building in world.get_tree().get_nodes_in_group("map_building") + world.get_tree().get_nodes_in_group("street_decoration_root"):
		var meshes: Array[MeshInstance3D] = []
		for child in building.find_children("*", "MeshInstance3D", true, false):
			meshes.append(child)
		merge(building, meshes)
	var chunks: Dictionary = {}
	var nodes: Dictionary = {}
	# Only builder-owned, non-colliding top-level box decorations enter street chunks.
	for child in world.get_children():
		if child.get_class() != "Node3D" or child.get_child_count() != 1 or not child.get_child(0) is MeshInstance3D:
			continue
		var key := Vector2i(floori(child.position.x / 32.0), floori(child.position.z / 32.0))
		if not chunks.has(key):
			chunks[key] = []
			nodes[key] = Node3D.new()
			world.add_child(nodes[key])
		chunks[key].append(child.get_child(0))
	for key in chunks:
		var meshes: Array[MeshInstance3D] = []
		meshes.assign(chunks[key])
		merge(nodes[key], meshes)
