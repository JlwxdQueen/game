extends RefCounted

# Preserves collision, groups and material selection of the original World.block API.
static func block(parent: Node3D, title: String, size: Vector3, at: Vector3, color: Color, solid: bool = true) -> Node3D:
	var node: Node3D = StaticBody3D.new() if solid else Node3D.new()
	node.name = title
	node.position = at
	parent.add_child(node)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var material_kind := "plain"
	if title in ["LaneDash", "Crosswalk"]:
		material_kind = "paint"
	elif title == "Ground":
		material_kind = "concrete"
	elif title in ["Boundary", "Cover"]:
		material_kind = "stone"
	elif title in ["Bin"]:
		material_kind = "dumpster"
	elif title == "CrateCover":
		material_kind = "wood"
	elif title == "ShopAwning":
		material_kind = "awning"
	mesh.material_override = preload("res://scripts/city_materials.gd").get_material(material_kind, color)
	node.add_child(mesh)
	if solid:
		if title != "Ground":
			node.add_to_group("police_obstacle")
		var shape := BoxShape3D.new()
		shape.size = size
		var collider := CollisionShape3D.new()
		collider.shape = shape
		node.add_child(collider)
	return node
