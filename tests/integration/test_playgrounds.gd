extends "res://addons/gut/test.gd"

const AssetLab = preload("res://scenes/playtest/asset_playground.tscn")
const DistrictLab = preload("res://scenes/playtest/district_playground.tscn")
const Library = preload("res://scripts/toolkit/asset_library.gd")
const Stage = preload("res://scripts/toolkit/showcase_stage.gd")
const Layout = preload("res://scripts/district_layout.gd")


func test_catalog_coverage_clear_walkways_and_navigation() -> void:
	var lab := AssetLab.instantiate()
	add_child_autofree(lab)
	assert_true(lab.ready_ok)
	var library := Library.new()
	library.scan()
	assert_eq(lab.exhibits.size(), library.entries.size())
	assert_true(lab.zones.has("characters"))
	assert_true(lab.zones.get("characters", []).has("hero"))
	var ids: Array = lab.exhibits.keys()
	for i in ids.size():
		var id: String = ids[i]
		var item: Dictionary = lab.exhibits[id]
		assert_true(library.entries.has(id), id)
		assert_eq(item.root.get_meta("asset_id"), id)
		assert_true(lab.zones[item.zone].has(id), id)
		var bounds := Stage.visible_bounds(item.root)
		var footprint := Rect2(Vector2(bounds.position.x, bounds.position.z), Vector2(bounds.size.x, bounds.size.z))
		assert_true(item.rect.grow(0.01).encloses(footprint), id)
		for j in range(i + 1, ids.size()):
			var other: Rect2 = lab.exhibits[ids[j]].rect
			if item.rect.grow(2.9).intersects(other.grow(2.9)):
				fail_test("Insufficient aisle: " + id + " / " + ids[j])
		assert_true(lab.ground_area.has_point(Vector2(item.spawn.x, item.spawn.z)), id)
	assert_eq(lab.camera.fov, Stage.CAMERA_FOV)
	assert_true(lab.camera.current)
	assert_false(lab.player.pistol.visible)
	lab._jump_to(ids[-1])
	await wait_physics_frames(12)
	assert_true(lab.player.is_on_floor())
	var before: Vector3 = lab.player.position
	Input.action_press("move_right")
	await wait_physics_frames(20)
	Input.action_release("move_right")
	assert_gt(lab.player.position.x, before.x + 0.5)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	lab._unhandled_input(wheel)
	assert_almost_eq(lab.zoom, 0.8, 0.001)
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_O
	lab._unhandled_input(key)
	assert_almost_eq(lab.zoom, 0.64, 0.001)
	key.physical_keycode = KEY_P
	lab._unhandled_input(key)
	assert_almost_eq(lab.zoom, 0.8, 0.001)
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	lab._unhandled_input(wheel)
	assert_almost_eq(lab.zoom, 1.0, 0.001)
	key.physical_keycode = KEY_O
	for i in 20:
		lab._unhandled_input(key)
	assert_almost_eq(lab.zoom, 0.22, 0.001)
	key.physical_keycode = KEY_P
	for i in 20:
		lab._unhandled_input(key)
	assert_almost_eq(lab.zoom, 1.8, 0.001)
	lab._select_zone(0)
	assert_eq(lab.asset_picker.get_item_text(0), ids[0])
	assert_almost_eq(lab.player.position, lab.exhibits[ids[0]].spawn, Vector3.ONE * 0.01)


func test_district_starts_in_existing_operations_with_car_and_population() -> void:
	var lab := DistrictLab.instantiate()
	add_child_autofree(lab)
	assert_false(lab.management_ui.visible)
	assert_eq(lab.economy.phase, lab.EconomyScript.Phase.OPERATIONS)
	assert_eq(lab.player.position, Layout.PLAYER_SPAWN)
	assert_eq(lab.car.position, Layout.CAR_SPAWN)
	assert_eq(lab.population_profile.car_limit, 2)
	assert_eq(lab.population_profile.walk_limit, 2)
	var interact := InputEventAction.new()
	interact.action = "interact"
	interact.pressed = true
	lab._unhandled_input(interact)
	assert_true(lab.car.occupied)
	assert_true(lab.player.driving)
