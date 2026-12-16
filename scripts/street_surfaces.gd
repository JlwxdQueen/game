extends RefCounted
const Materials = preload("res://scripts/city_materials.gd")
const Contact = preload("res://scripts/contact_shadows.gd")

func build(world: Node3D) -> void:
	# Three repair silhouettes, varied size and age, clustered in the reference street.
	for data in [Vector3(-46.5, 0.083, 8), Vector3(-49.8, 0.083, 26), Vector3(-45.8, 0.083, 54), Vector3(-50.5, 0.083, 66)]:
		var index := int(data.z) % 3
		patch(world, data, Vector2(2.2 + index * 0.7, 2.8 + index * 1.5), index)
	for at in [Vector3(-49.5, 0.099, 14), Vector3(-45.5, 0.099, 61)]:
		var quad := Materials.panel(world, at, Vector2(3.2, 5.5), "paper")
		quad.rotation.x = -PI / 2
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/textures/ps2/crack_decal.png")
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		m.roughness = 1.0
		quad.material_override = m
		quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Manholes are textured circles instead of featureless slabs.
	for at in [Vector3(-46.2, 0.105, 18), Vector3(-50, 0.105, 56)]:
		var mesh := Materials.panel(world, at, Vector2(1.05, 1.05), "manhole")
		mesh.rotation.x = -PI / 2
	# Curb dirt is narrow and intermittent, rather than a full-road grunge layer.
	for x in [-54.8, -41.2]:
		for data in [Vector2(8, 9), Vector2(24, 6), Vector2(57, 12), Vector2(69, 4)]:
			Contact.stamp(world, Vector3(x, 0.101, data.x), Vector2(0.9, data.y), 0.20)
	Contact.stamp(world, Vector3(-53.4, 0.102, 21), Vector2(1.1, 2.2), 0.24)
	static_contacts(world)

func patch(world: Node3D, at: Vector3, size: Vector2, variant: int) -> void:
	var polygon := [Vector2(-0.5,-0.43), Vector2(0.28,-0.5), Vector2(0.48,-0.29), Vector2(0.5,0.44), Vector2(0.15,0.5), Vector2(-0.46,0.43), Vector2(-0.5,0.1)]
	if variant == 1:
		polygon = [Vector2(-0.5,-0.5), Vector2(0.43,-0.5), Vector2(0.5,0.16), Vector2(0.3,0.18), Vector2(0.3,0.5), Vector2(-0.5,0.43)]
	var mesh := MeshInstance3D.new()
	var surface := ImmediateMesh.new()
	surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in polygon.size():
		var a: Vector2 = polygon[i] * size
		var b: Vector2 = polygon[(i+1) % polygon.size()] * size
		surface.surface_set_normal(Vector3.UP)
		surface.surface_add_vertex(Vector3.ZERO)
		surface.surface_add_vertex(Vector3(a.x, 0, a.y))
		surface.surface_add_vertex(Vector3(b.x, 0, b.y))
	surface.surface_end()
	mesh.mesh = surface
	mesh.position = at
	mesh.material_override = Materials.get_material("tar_patch", Color("66645d").lightened(variant * 0.06))
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mesh)

func static_contacts(world: Node3D) -> void:
	for body in world.get_tree().get_nodes_in_group("police_obstacle"):
		for shape in body.get_children():
			if not shape is CollisionShape3D or not shape.shape is BoxShape3D:
				continue
			var dimensions: Vector3 = shape.shape.size
			var at: Vector3 = shape.global_position
			if maxf(dimensions.x, dimensions.z) > 6 or at.y - dimensions.y * 0.5 > 0.35:
				continue
			var stamp := Contact.stamp(world, Vector3(at.x, 0.104, at.z), Vector2(dimensions.x + 0.7, dimensions.z + 0.7), 0.32)
			stamp.rotation.y = shape.global_rotation.y
