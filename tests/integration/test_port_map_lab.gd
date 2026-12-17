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
		assert_true(lab.car.is_on_floor())
		assert_false(lab.car.is_on_wall())
		assert_lt(lab.car.position.distance_to(Vector3(24, 0, 36)), 0.05)
