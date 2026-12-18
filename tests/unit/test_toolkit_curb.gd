extends "res://addons/gut/test.gd"

const Library = preload("res://scripts/toolkit/asset_library.gd")
const Factory = preload("res://scripts/toolkit/asset_factory.gd")

func test_curb_assets_share_one_material_and_fit_placement_bounds() -> void:
	var library := Library.new()
	library.scan()
	var root := Node3D.new()
	add_child_autofree(root)
	var enamel := load("res://assets/models/curb/enamel.tres")
	for id in ["twin_lantern", "collection_box", "litter_basket", "plug_hydrant",
			"dispatch_box", "herald_box", "speed_30", "no_parking"]:
		var entry: Dictionary = library.entries[id]
		assert_has(entry.zones, "sidewalk")
		assert_true(entry.collision)
		var host := Factory.create(root, entry)
		var body: StaticBody3D = host.get_child(0)
		var model: MeshInstance3D = body.get_node("Model")
		var collider: CollisionShape3D = body.get_node("Collision")
		var size := Vector3(entry.size[0], entry.size[1], entry.size[2])
		var envelope := AABB(Vector3(-size.x / 2, 0, -size.z / 2), size).grow(.001)
		var bounds := model.transform * model.mesh.get_aabb()
		var box: BoxShape3D = collider.shape
		var solid := collider.transform * AABB(-box.size / 2, box.size)
		assert_true(envelope.encloses(bounds), id)
		assert_true(envelope.encloses(solid), id)
		assert_almost_eq(bounds.position.y, 0.0, .001, id)
		assert_almost_eq(solid.position.y, 0.0, .001, id)
		assert_same(model.material_override, enamel)
		assert_eq(model.mesh.get_surface_count(), 1)
		assert_between(model.mesh.get_faces().size() / 3, 1, 360, id)
