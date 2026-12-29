extends "res://addons/gut/test.gd"
const Library = preload("res://scripts/toolkit/asset_library.gd")
func test_existing_assets_resolve_and_return_copies() -> void:
	var library := Library.new()
	library.scan()
	assert_eq(library.errors.size(), 0, str(library.errors))
	assert_eq(library.list_assets("buildings").size(), 11)
	assert_eq(library.list_assets("vehicles").size(), 9)
	var assets := library.list_assets()
	assets[0].size[0] = 999
	assert_ne(library.entries[assets[0].id].size[0], 999.0)
func test_invalid_or_duplicate_registration_is_rejected() -> void:
	var library := Library.new()
	library.scan()
	assert_false(library.register(library.entries.sedan))
	assert_false(library.register({"id":"bad"}))
	var entry: Dictionary = library.entries.sedan.duplicate(true)
	entry.id = "missing"
	entry.path = "res://absent.tscn"
	assert_false(library.register(entry))
	assert_false(library.entries.has("missing"))
	entry.id = "wrong_resource_type"
	entry.path = "res://resources/buildings/red_corner.tres"
	assert_false(library.register(entry))
	assert_false(library.register({"id":"unknown_recipe","category":"street","kind":"recipe","recipe":"absent","size":[1,1,1],"zones":["courtyard"],"collision":false,"materials":[]}))


func test_fleet_fits_parking_envelopes_and_uses_one_body_per_car() -> void:
	var factory = preload("res://scripts/toolkit/asset_factory.gd")
	var library := Library.new()
	library.scan()
	for id in ["yellow_cab", "utility_suv", "work_pickup", "step_van"]:
		var entry: Dictionary = library.entries[id]
		var root := Node3D.new()
		add_child_autofree(root)
		var host: Node3D = factory.create(root, entry)
		var car: StaticBody3D = host.get_child(0)
		assert_eq(car.paint, Color(entry.paint))
		assert_true(car.is_in_group("parked_vehicle"))
		var shapes := car.find_children("*","CollisionShape3D",true,false)
		assert_eq(shapes.size(), 1)
		var shape: CollisionShape3D = shapes[0]
		var size := Vector3(entry.size[0],entry.size[1],entry.size[2])
		var envelope := AABB(Vector3(-size.x/2,0,-size.z/2),size).grow(0.001)
		assert_true(envelope.encloses(shape.transform * shape.shape.get_debug_mesh().get_aabb()), id)
		var bounds := AABB(Vector3.UP * 0.5, Vector3.ZERO)
		var triangles := 0
		var textured := false
		for child in car.find_children("*","MeshInstance3D",true,false):
			bounds = bounds.merge(child.transform * child.mesh.get_aabb())
			triangles += child.mesh.get_faces().size() / 3
			if child.material_override.albedo_texture == preload("res://assets/textures/fleet_panels.png"):
				textured = true
		assert_true(textured, id)
		assert_true(envelope.encloses(bounds), id)
		assert_almost_eq(bounds.position.y, 0.0, 0.001, id)
		assert_true(bounds.size.z > size.z * 0.95 and bounds.size.y > size.y * 0.95, id)
		assert_between(triangles, 1, 850, id)


func test_batch_preserves_painted_panels_and_trim_on_every_vehicle() -> void:
	var factory = preload("res://scripts/toolkit/asset_factory.gd")
	var batch = preload("res://scripts/city_mesh_batch.gd")
	var library := Library.new()
	library.scan()
	var root := Node3D.new()
	add_child_autofree(root)
	for entry in library.list_assets("vehicles"):
		var host: Node3D = factory.create(root, entry)
		var car: StaticBody3D = host.get_child(0)
		var parts: Array[MeshInstance3D] = []
		parts.assign(car.find_children("*", "MeshInstance3D", true, false))
		var vertices := 0
		for part in parts:
			vertices += part.mesh.get_faces().size()
		batch.merge(car, parts)
		var mesh: ArrayMesh = car.get_node("BatchedDecoration").mesh
		assert_eq(mesh.get_faces().size(), vertices, entry.id)
		assert_between(mesh.get_surface_count(), 1, 8, entry.id)
		var atlas := false
		for i in mesh.get_surface_count():
			if mesh.surface_get_material(i).albedo_texture == preload("res://assets/textures/fleet_panels.png"):
				atlas = true
		assert_true(atlas, entry.id)

func test_streetscape_catalog_geometry_and_collision_metadata() -> void:
	var factory = preload("res://scripts/toolkit/asset_factory.gd")
	var library := Library.new()
	library.scan()
	var entries: Array = JSON.parse_string(FileAccess.get_file_as_string("res://resources/toolkit/assets/streetscape.json"))
	var root := Node3D.new()
	add_child_autofree(root)
	for entry in entries:
		var asset: Node3D = factory.create(root,library.entries[entry.id])
		var shapes := asset.find_children("*","CollisionShape3D",true,false)
		assert_eq(not shapes.is_empty(),entry.collision,entry.id)
		var extent := Vector3(entry.size[0],entry.size[1],entry.size[2])
		var envelope := AABB(Vector3(-extent.x/2,0,-extent.z/2),extent).grow(.001)
		for shape in shapes:
			assert_true(envelope.encloses(shape.global_transform*shape.shape.get_debug_mesh().get_aabb()),entry.id)
		var parts := asset.find_children("*","MeshInstance3D",true,false)
		assert_gt(parts.size(),0,entry.id)
		var triangles := 0
		for part in parts: triangles += part.mesh.get_faces().size()/3
		assert_between(triangles,1,1000,entry.id)
		asset.free()
	assert_false(factory.check(library.entries.red_corner,{"storefront":"missing"}).is_empty())

func test_planting_seed_controls_canopy_and_preserves_material() -> void:
	var factory = preload("res://scripts/toolkit/asset_factory.gd")
	var library := Library.new()
	library.scan()
	var root := Node3D.new()
	add_child_autofree(root)
	var crowns: Array = []
	for seed_value in [18,18,19]:
		var tree: Node3D = factory.create(root,library.entries.plane_tree,{"seed":seed_value})
		for part in tree.find_children("*","MeshInstance3D",true,false):
			if part.material_override is StandardMaterial3D and part.material_override.albedo_texture == preload("res://assets/textures/street_foliage.png"):
				crowns.append(part)
	assert_eq(crowns.size(),3)
	assert_eq(crowns[0].mesh.get_faces(),crowns[1].mesh.get_faces())
	assert_true(crowns[1].mesh.get_faces() != crowns[2].mesh.get_faces())
	assert_same(crowns[0].material_override,crowns[2].material_override)


func test_hero_sedan_native_visual_contract() -> void:
	var library := Library.new()
	library.scan()
	var entry: Dictionary = library.entries.hero_sedan
	var root := Node3D.new()
	add_child_autofree(root)
	var host := preload("res://scripts/toolkit/asset_factory.gd").create(root, entry)
	var car: StaticBody3D = host.get_child(0)
	assert_true(car.is_in_group("parked_vehicle"))
	assert_eq(car.find_children("*", "CollisionShape3D", true, false).size(), 1)
	var bounds: AABB = preload("res://scripts/toolkit/showcase_stage.gd").visible_bounds(car)
	assert_almost_eq(bounds.size, Vector3(2.18, 1.43, 5.36), Vector3.ONE * 0.001)
	assert_almost_eq(bounds.position.y, 0.0, 0.001)
	var parts := car.find_children("*", "MeshInstance3D", true, false)
	assert_eq(parts.size(), 10)
	var triangles := 0
	for part in parts:
		assert_eq(part.mesh.get_surface_count(), 1)
		var arrays: Array = part.mesh.surface_get_arrays(0)
		assert_eq(arrays[Mesh.ARRAY_VERTEX].size(), arrays[Mesh.ARRAY_TEX_UV].size())
		assert_eq(arrays[Mesh.ARRAY_VERTEX].size(), arrays[Mesh.ARRAY_NORMAL].size())
		assert_gt(arrays[Mesh.ARRAY_INDEX].size(), 0)
		assert_true(part.material_override.vertex_color_use_as_albedo)
		triangles += part.mesh.get_faces().size() / 3
	assert_eq(triangles, 774)
	# The reusable visual is collision-free, independent of the parked wrapper.
	var visual := preload("res://assets/models/hero_sedan/hero_sedan_visual.tscn").instantiate()
	add_child_autofree(visual)
	assert_eq(visual.find_children("*", "CollisionShape3D", true, false).size(), 0)


func test_hero_catalog_preserves_static_skinned_view_on_pack_and_reload() -> void:
	var library := Library.new()
	library.scan()
	assert_eq(library.errors, [])
	var characters := library.list_assets("characters")
	var heroes := characters.filter(func(item): return item.id == "hero")
	assert_eq(heroes.size(), 1)
	if heroes.size() != 1: return
	var entry: Dictionary = heroes[0]
	assert_eq(entry.id, "hero")
	assert_eq(entry.zones, [])
	assert_false(entry.collision)
	assert_eq(library.list_assets("vehicles").size(), 9)
	var factory = preload("res://scripts/toolkit/asset_factory.gd")
	var root := Node3D.new()
	add_child_autofree(root)
	var host: Node3D = factory.create(root, entry)
	assert_eq(host.get_meta("asset_id"), "hero")
	_assert_static_hero(host)
	var packed: PackedScene = factory.pack(host)
	assert_not_null(packed)
	if packed == null: return
	assert_eq(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.toolkit-cache")), OK)
	var path := "res://.toolkit-cache/char10-hero-%s-%s.tscn" % [OS.get_process_id(), Time.get_ticks_usec()]
	var saved := ResourceSaver.save(packed, path)
	assert_eq(saved, OK)
	if saved != OK: return
	var reloaded: PackedScene = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	assert_not_null(reloaded)
	if reloaded != null:
		var copy: Node3D = reloaded.instantiate()
		add_child_autofree(copy)
		_assert_static_hero(copy)
	assert_eq(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)), OK)


func _assert_static_hero(host: Node3D) -> void:
	assert_eq(host.find_children("*", "CollisionObject3D", true, false).size(), 0)
	assert_eq(host.find_children("*", "CollisionShape3D", true, false).size(), 0)
	var meshes := host.find_children("*", "MeshInstance3D", true, false)
	assert_eq(meshes.size(), 1)
	if meshes.size() != 1: return
	var body: MeshInstance3D = meshes[0]
	var skeleton := body.get_node_or_null(body.skeleton) as Skeleton3D
	assert_not_null(skeleton)
	assert_not_null(body.skin)
	if skeleton == null or body.skin == null: return
	assert_eq(skeleton.get_bone_count(), 22)
	assert_eq(body.skin.get_bind_count(), 22)
	assert_eq(body.mesh.get_surface_count(), 1)
	assert_eq(body.get_active_material(0).albedo_texture.resource_path, "res://assets/textures/characters/harbor.png")
	var bounds: AABB = preload("res://scripts/toolkit/showcase_stage.gd").visible_bounds(host)
	assert_almost_eq(bounds.size, Vector3(0.848, 1.78, 0.463), Vector3.ONE * 0.005)
	assert_almost_eq(bounds.position.y, 0.0, 0.005)
	for animator in host.find_children("*", "AnimationPlayer", true, false):
		assert_eq(animator.autoplay, "")
		assert_false(animator.is_playing())
	for node in host.find_children("*", "Node", true, false):
		assert_null(node.get_script())
