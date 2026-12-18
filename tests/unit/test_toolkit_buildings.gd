extends "res://addons/gut/test.gd"
const Factory = preload("res://scripts/toolkit/asset_factory.gd")
const Library = preload("res://scripts/toolkit/asset_library.gd")
func test_profile_is_copied_and_scene_survives_reload_without_duplicate_geometry() -> void:
	var library := Library.new()
	library.scan()
	var root := Node3D.new()
	add_child_autofree(root)
	var original: Resource = load(library.entries.red_corner.path)
	var floors: int = original.floors
	var building := Factory.create(root,library.entries.red_corner,{"width":12,"depth":10,"floors":2,"roof":true,"escape":true,"shop":"PAWN  CASH"})
	assert_eq(original.floors,floors)
	assert_eq(building.get_meta("body_size"),Vector3(12,5.6,10))
	assert_gt(building.find_children("*","MultiMeshInstance3D",true,false).size(),0)
	var before := building.find_children("*","MeshInstance3D",true,false).size()
	var scene := Factory.pack(building)
	var copy := scene.instantiate()
	add_child_autofree(copy)
	assert_eq(copy.find_children("*","MeshInstance3D",true,false).size(),before)
	assert_gt(copy.find_children("*","CollisionShape3D",true,false).size(),0)
func test_invalid_parameters_are_rejected_before_allocation() -> void:
	var library := Library.new()
	library.scan()
	assert_gt(Factory.check(library.entries.red_corner,{"floors":99}).size(),0)
	assert_gt(Factory.check(library.entries.red_corner,{"width":-2}).size(),0)
	assert_gt(Factory.check(library.entries.red_corner,{"window_spacing":0}).size(),0)

func test_disabling_optional_modules_does_not_mutate_shared_profile() -> void:
	var library := Library.new()
	library.scan()
	var root := Node3D.new()
	add_child_autofree(root)
	var building := Factory.create(root,library.entries.red_corner,{"width":18,"depth":12,"floors":3,"air_conditioners":false,"roof":false,"escape":false})
	assert_eq(building.find_children("TankLeg*","Node3D",true,false).size(),0)
	assert_eq(building.find_children("AirConditioner*","Node3D",true,false).size(),0)
	assert_eq(building.find_children("*","MultiMeshInstance3D",true,false).size(),0)
	assert_eq(Factory.check(library.entries.red_corner,{"floors":"three"}).size(),1)

func test_compound_lots_keep_passages_open_after_baking() -> void:
	var library := Library.new()
	library.scan()
	var root := Node3D.new()
	add_child_autofree(root)
	var counts := {"garden_court": 5, "terrace_barber": 3, "bridge_flats": 3}
	for id in counts:
		var entry: Dictionary = library.entries[id]
		assert_false(Factory.check(entry, {"width": 6}).is_empty())
		var building := Factory.create(root, entry)
		var copy := Factory.pack(building).instantiate() as Node3D
		add_child_autofree(copy)
		var shapes := copy.find_children("*", "CollisionShape3D", true, false)
		assert_eq(shapes.size(), counts[id], id)
		var extent := Vector3(entry.size[0], entry.size[1], entry.size[2])
		var parcel := AABB(Vector3(-extent.x/2, 0, -extent.z/2), extent).grow(.001)
		var passage := AABB(Vector3(-2, .01, -2), Vector3(4, 2.4, 13))
		if id == "bridge_flats":
			passage = AABB(Vector3(-3, .01, -11), Vector3(6, 5.5, 22))
		var spans_center := false
		for collider in shapes:
			var size: Vector3 = collider.shape.size
			var box: AABB = collider.global_transform * AABB(-size/2, size)
			assert_true(parcel.encloses(box), id)
			if size.y > 2:
				assert_true(collider.get_parent().is_in_group("camera_obstacle"), id)
			if id != "terrace_barber":
				assert_false(box.intersects(passage), id)
			if box.has_point(Vector3(0, 7, 0)):
				spans_center = true
		assert_eq(spans_center, id != "garden_court", id)
		for mesh in copy.find_children("*", "MeshInstance3D", true, false):
			var bounds: AABB = mesh.global_transform * mesh.get_aabb()
			assert_true(parcel.grow(.15).encloses(bounds), id + str(bounds))
