extends "res://addons/gut/test.gd"

const Lab = preload("res://scenes/tests/port_map_lab.tscn")
const Drive = preload("res://tests/drive_helpers.gd")
var lab: Node3D


func before_each() -> void:
	lab = Lab.instantiate()
	add_child_autofree(lab)
	await get_tree().physics_frame


func test_export_matches_source_and_lab_owns_view() -> void:
	var source = JSON.parse_string(FileAccess.get_file_as_string("res://resources/maps/port/district.json"))
	assert_eq_deep(lab.get_node("District").get_meta("toolkit_config"), source)
	for type in ["Camera3D", "DirectionalLight3D", "WorldEnvironment"]:
		assert_eq(lab.find_children("*", type, true, false).size(), 1, type)
	assert_true(lab.camera.current)
	assert_true(lab.car.occupied)


func test_bend_and_both_exits_with_reset() -> void:
	for end_z in [-44, 36]:
		var start := Engine.get_physics_frames()
		var route: Array[Vector3] = [Vector3(24, 0, -4), Vector3(-24, 0, -4), Vector3(-24, 0, end_z)]
		assert_true(await Drive.drive(lab, route))
		print("Port exit z=%d: %.2f s" % [end_z, float(Engine.get_physics_frames() - start) / Engine.physics_ticks_per_second])
		assert_lt(lab.car.position.distance_to(route.back()), 3.0)
		Input.action_press("move_forward")
		Input.action_press("move_left")
		await wait_physics_frames(10)
		Input.action_release("move_forward")
		Input.action_release("move_left")
		assert_gt(lab.car.velocity.length(), 1.0)
		var event := InputEventAction.new()
		event.action = "reset"
		event.pressed = true
		lab.get_viewport().push_input(event)
		assert_eq(lab.car.position, Vector3(24, 0.1, 36))
		assert_eq(lab.car.rotation, Vector3.ZERO)
		assert_eq(lab.car.velocity, Vector3.ZERO)
		assert_eq(lab.car.steering_angle, 0.0)
		await wait_physics_frames(10)
		assert_true(lab.car.has_wheel_support())
		assert_false(lab.car.is_on_wall())
		assert_lt(lab.car.position.distance_to(Vector3(24, 0, 36)), 0.05)


func test_hero_sedan_visual_and_steering_pivots() -> void:
	var car: CharacterBody3D = lab.car
	var visual := car.get_node("Visual") as Node3D
	assert_eq(visual.scene_file_path, "res://assets/models/hero_sedan/hero_sedan_visual.tscn")
	var shapes := car.find_children("*", "CollisionShape3D", true, false)
	assert_eq(shapes.size(), 1)
	var collider: CollisionShape3D = shapes[0]
	assert_almost_eq(collider.shape.size, Vector3(1.96, 1.13, 5.22), Vector3.ONE * 0.001)
	assert_almost_eq(collider.position.y - collider.shape.size.y / 2.0, 0.30, 0.001)
	assert_eq(car.front_wheels.size(), 2)
	assert_eq(car.wheels.size(), 4)
	lab._reset_car()
	for wheel in car.front_wheels:
		assert_same(wheel.get_parent(), visual)
		assert_almost_eq(wheel.position.z, -1.52, 0.001)
		assert_almost_eq(wheel.position.y, 0.34, 0.001)
		assert_almost_eq(absf(wheel.position.x), 0.87, 0.001)
		assert_eq(wheel.find_children("*", "MeshInstance3D", true, false).size(), 2)
	assert_almost_eq(car.front_wheels[0].position.x, -car.front_wheels[1].position.x, 0.001)
	Input.action_press("move_left")
	await wait_physics_frames(12)
	Input.action_release("move_left")
	assert_gt(car.steering_angle, 0.1)
	for wheel in car.front_wheels:
		assert_almost_eq(wheel.rotation.y, car.steering_angle, 0.001)
	lab._reset_car()
	for wheel in car.front_wheels:
		assert_eq(wheel.rotation.y, 0.0)
