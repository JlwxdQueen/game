extends "res://addons/gut/test.gd"

const Lab = preload("res://scenes/tests/character_lab.tscn")
const YardSource := "res://resources/toolkit/examples/character_yard.json"
const WorldCameraOffset := Vector3(0, 26, 18)
const MoveAction := "move_forward"

var lab: Node3D


func before_each() -> void:
	lab = Lab.instantiate()
	add_child_autofree(lab)
	await wait_physics_frames(10)


func after_each() -> void:
	for action in [MoveAction, "move_left", "move_right", "move_back", "handbrake"]:
		Input.action_release(action)


func test_export_matches_source_and_has_the_expected_course() -> void:
	assert_true(lab.player.model.has_node("HarborD/Adult/Skeleton3D/Harbor"))
	var yard := lab.get_node("Yard")
	assert_eq_deep(yard.get_meta("toolkit_config"),
		JSON.parse_string(FileAccess.get_file_as_string(YardSource)))
	var generated := yard.get_node("Generated")
	var west := _collision_box(generated.get_node("gap_west"))
	var middle := _collision_box(generated.get_node("gap_middle"))
	var east := _collision_box(generated.get_node("gap_east"))
	var narrow := _left_edge(middle) - _right_edge(west)
	var wide := _left_edge(east) - _right_edge(middle)
	var diameter: float = lab.player.body_shape.radius * 2.0
	assert_almost_eq(narrow, 0.6, 0.001)
	assert_almost_eq(wide, 1.2, 0.001)
	assert_lt(narrow, diameter)
	assert_gt(wide, diameter)
	assert_eq(generated.get_node("decorative_curb").find_children("*", "StaticBody3D", true, false).size(), 0)
	assert_almost_eq(_collision_box(generated.get_node("physical_step")).shape.size.y, 0.29, 0.001)
	assert_not_null(generated.get_node_or_null("car_pocket"))
	assert_almost_eq(_collision_box(lab.get_node("LowStep")).shape.size.y, 0.12, 0.001)
	assert_lt(lab.get_node("YardSpotEast").position.distance_to(lab.start.position), 25.0)


func test_capsule_is_blocked_by_narrow_gap_and_can_clear_wide_gap() -> void:
	for x in [-2.6, 2.3]:
		lab.player.global_position = Vector3(x, 0.1, -5)
		lab.player.velocity = Vector3.ZERO
		await wait_physics_frames(10)
		Input.action_press(MoveAction)
		await wait_physics_frames(60)
		Input.action_release(MoveAction)
		if x < 0:
			assert_gt(lab.player.position.z, -7.0)
			assert_lt(lab.speed, 0.05)
			assert_lt(lab.player.get_motion_feedback().local_velocity.length(), 0.05)
		else:
			assert_lt(lab.player.position.z, -9.0)


func test_real_player_can_walk_stop_and_reset_twice() -> void:
	assert_true(lab.player.is_on_floor())
	assert_same(lab.player.camera, lab.camera)
	assert_true(lab.camera.current)
	assert_eq(lab.find_children("*", "Camera3D", true, false).size(), 1)
	assert_eq(lab.camera.fov, 49.0)
	assert_eq(lab.camera.far, 250.0)
	for attempt in 2:
		Input.action_press(MoveAction)
		await wait_physics_frames(30)
		Input.action_release(MoveAction)
		assert_lt(lab.player.position.z, lab.start.position.z - 1.0, "walk %d" % attempt)
		assert_almost_eq(lab.speed, 6.0, 0.05)
		assert_true(lab.camera.position.is_equal_approx(lab.camera_target + WorldCameraOffset))
		assert_gt(lab.camera_target.z, lab.player.position.z)
		assert_true((-lab.camera.global_basis.z).is_equal_approx(-WorldCameraOffset.normalized()))
		await wait_physics_frames(24)
		assert_lt(lab.speed, 0.05)
		assert_between(lab.stop_time, 0.15, 0.23)

		var reset := InputEventAction.new()
		reset.action = "reset"
		reset.pressed = true
		lab.get_viewport().push_input(reset)
		assert_eq(lab.find_children("*", "CharacterBody3D", true, false).size(), 2)
		assert_eq(lab.player.find_children("*", "CollisionShape3D", true, false).size(), 1)
		assert_eq(lab.player.global_transform, lab.start.global_transform)
		assert_eq(lab.player.velocity, Vector3.ZERO)
		assert_eq(lab.player.get_motion_feedback().local_velocity, Vector2.ZERO)
		assert_eq(lab.player.get_motion_feedback().yaw_delta, 0.0)
		assert_eq(lab.speed, 0.0)
		assert_eq(lab.stop_time, 0.0)
		assert_true(lab.camera.global_position.is_equal_approx(lab.start.global_position + WorldCameraOffset))
		await wait_physics_frames(10)
		assert_true(lab.player.is_on_floor())


func _collision_box(placement: Node) -> CollisionShape3D:
	return placement.find_children("*", "CollisionShape3D", true, false).front()


func _left_edge(box: CollisionShape3D) -> float:
	return box.global_position.x - box.shape.size.x * box.global_basis.x.length() / 2.0


func _right_edge(box: CollisionShape3D) -> float:
	return box.global_position.x + box.shape.size.x * box.global_basis.x.length() / 2.0

func test_low_step_in_lab_is_traversable() -> void:
	lab.player.global_position = Vector3(4.5, 0.1, 6.7)
	lab.player.velocity = Vector3.ZERO
	await wait_physics_frames(12)
	Input.action_press(MoveAction)
	var peak := 0.0
	for tick in 50:
		await wait_physics_frames(1)
		peak = maxf(peak, lab.player.position.y)
	Input.action_release(MoveAction)
	assert_between(peak, 0.10, 0.16)
	assert_lt(lab.player.position.z, 3.0)
	assert_almost_eq(lab.player.position.y, 0.0, 0.02)


func _action(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	lab._unhandled_input(event)


func _approach_car() -> void:
	lab.player.global_position = lab.car.global_position + Vector3(2.1, 0.15, 0)
	lab.player.velocity = Vector3.ZERO
	await wait_physics_frames(3)


func test_profiles_and_reset() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_TAB
	event.pressed = true
	lab._unhandled_input(event)
	assert_true(lab.alternate_profile)
	assert_eq(lab.player.walk_speed, 3.2)
	assert_eq(lab.player.run_speed, 6.0)
	Input.action_press(MoveAction)
	await wait_physics_frames(30)
	Input.action_release(MoveAction)
	assert_almost_eq(lab.speed, 3.2, 0.05)
	_action("reset")
	assert_true(lab.alternate_profile)
	lab._unhandled_input(event)
	assert_false(lab.alternate_profile)
	assert_eq(lab.player.walk_speed, 6.0)
	assert_eq(lab.player.run_speed, 9.0)


func test_transfer_camera_and_held_input() -> void:
	_action("interact")
	assert_false(lab.car.occupied)
	await _approach_car()
	Input.action_press(MoveAction)
	var before: Vector3 = lab.camera_target
	_action("interact")
	assert_true(lab.car.occupied)
	assert_true(lab.player.driving)
	assert_false(lab.player.visible)
	assert_eq(lab.player.collision_layer, 0)
	assert_eq(lab.player.collision_mask, 0)
	assert_eq(lab.player.velocity, Vector3.ZERO)
	assert_eq(lab.camera_target, before)
	await wait_physics_frames(20)
	assert_eq(lab.car.speed_kmh(), 0)
	assert_lt(lab.camera_target.distance_to(lab.car.global_position), before.distance_to(lab.car.global_position))
	assert_true((-lab.camera.global_basis.z).is_equal_approx(-WorldCameraOffset.normalized()))
	Input.action_release(MoveAction)
	await wait_physics_frames(2)
	Input.action_press(MoveAction)
	await wait_physics_frames(20)
	assert_gt(lab.car.speed_kmh(), 5)
	_action("interact")
	assert_true(lab.car.occupied)
	lab.car.velocity = Vector3.ZERO
	before = lab.camera_target
	_action("interact")
	assert_false(lab.car.occupied)
	assert_false(lab.player.driving)
	assert_true(lab.player.visible)
	assert_eq(lab.player.collision_layer, 1)
	assert_eq(lab.player.collision_mask, 1)
	assert_eq(lab.camera_target, before)
	await wait_physics_frames(10)
	assert_lt(lab.speed, 0.05)
	Input.action_release(MoveAction)
	await wait_physics_frames(2)
	Input.action_press(MoveAction)
	await wait_physics_frames(10)
	assert_gt(lab.speed, 0.5)


func test_exit_uses_available_candidate_and_refuses_when_all_blocked() -> void:
	await _approach_car()
	_action("interact")
	var offsets: Array = preload("res://scripts/core/vehicle_transfer.gd").CAR_EXITS
	var blockers: Array[StaticBody3D] = []
	for offset in offsets:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.9, 1.8, 0.9)
		shape.shape = box
		body.add_child(shape)
		lab.add_child(body)
		body.global_position = lab.car.global_transform * offset + Vector3(0, 0.85, 0)
		blockers.append(body)
	await wait_physics_frames(3)
	_action("interact")
	assert_true(lab.car.occupied)
	assert_false(lab.player.visible)
	blockers[1].queue_free()
	await wait_physics_frames(3)
	var expected: Vector3 = lab.car.global_transform * offsets[1]
	_action("interact")
	assert_false(lab.car.occupied)
	assert_true(lab.player.global_position.is_equal_approx(expected))


func test_pause_and_reset_from_vehicle() -> void:
	await _approach_car()
	_action("interact")
	Input.action_press(MoveAction)
	await wait_physics_frames(12)
	_action("pause_game")
	var car_position: Vector3 = lab.car.global_position
	var car_velocity: Vector3 = lab.car.velocity
	var camera_position: Vector3 = lab.camera.global_position
	await wait_physics_frames(12)
	assert_eq(lab.car.global_position, car_position)
	assert_eq(lab.car.velocity, car_velocity)
	assert_eq(lab.camera.global_position, camera_position)
	_action("interact")
	assert_true(lab.car.occupied)
	_action("pause_game")
	assert_false(lab.paused)
	await wait_physics_frames(3)
	assert_lt(lab.car.velocity.length(), car_velocity.length())
	_action("pause_game")
	_action("reset")
	assert_false(lab.paused)
	assert_false(lab.car.occupied)
	assert_false(lab.player.driving)
	assert_eq(lab.car.global_transform, lab.car_start.global_transform)
	assert_eq(lab.car.velocity, Vector3.ZERO)
	assert_eq(lab.player.velocity, Vector3.ZERO)
	assert_eq(lab.camera_target, lab.start.global_position)
	assert_eq(lab.find_children("*", "CharacterBody3D", true, false).size(), 2)
	await wait_physics_frames(12)
	assert_lt(lab.speed, 0.05)


func _camera_cycle() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_C
	event.pressed = true
	lab._unhandled_input(event)


func test_walking_stays_centered_during_sprint_and_obsolete_keys() -> void:
	assert_eq(lab.camera_follow.mode_name(), "Hybrid")
	assert_true(lab.camera_follow.lead_enabled)
	assert_eq(lab.camera_follow.lead_seconds, 0.8)
	assert_eq(lab.camera_follow.lead_max, 8.0)
	lab.player.global_position = Vector3(-3.0, 0.1, 12.0)
	lab.player.velocity = Vector3.ZERO
	lab.camera_follow.reset(lab.player.global_position)
	lab._position_camera()
	await wait_physics_frames(3)
	var before: Vector3 = lab.player.global_position
	Input.action_press("move_right")
	Input.action_press("sprint")
	await wait_physics_frames(55)
	Input.action_release("move_right")
	Input.action_release("sprint")
	var displacement: Vector3 = lab.player.global_position - before
	assert_gt(displacement.x, 3.5)
	assert_lt(absf(displacement.z), 0.12)
	for key in [KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_F]:
		_lab_key(key)
	await wait_physics_frames(120)
	assert_eq(lab.camera_follow.yaw, 0.0)
	assert_eq(lab.camera_follow.lead, Vector2.ZERO)
	assert_eq(lab.camera_follow.look_target(), lab.camera_follow.center)
	assert_almost_eq(lab.camera_follow.center, lab.player.global_position, Vector3.ONE * 0.01)
	_camera_cycle()
	assert_eq(lab.camera_follow.mode_name(), "Static")
	assert_eq(lab.camera_follow.yaw, 0.0)


func _lab_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	lab._unhandled_input(event)


func _start_open_drive(mode: int, lead_on: bool) -> void:
	lab.camera_mode = mode
	lab.camera_follow.set_mode(mode)
	lab.look_ahead_enabled = lead_on
	lab._apply_lead_settings()
	_action("reset")
	# Open part of the existing yard, away from the narrow walking course.
	lab.car.global_position = Vector3(0, 0.1, 12)
	await wait_physics_frames(5)
	await _approach_car()
	_action("interact")
	assert_true(lab.car.occupied)


func test_drive_camera_does_not_change_car_trajectory_and_exit_returns_yaw() -> void:
	var reference: Transform3D
	for mode in [0, 1, 2]:
		await _start_open_drive(mode, mode != 0)
		Input.action_press("move_forward")
		for i in 55:
			await get_tree().physics_frame
		if mode == 0:
			assert_eq(lab.camera_follow.lead, Vector2.ZERO)
		else:
			assert_gt(lab.camera_follow.lead.length(), 0.5)
		Input.action_press("move_left")
		for i in 36:
			await get_tree().physics_frame
		Input.action_press("handbrake")
		for i in 18:
			await get_tree().physics_frame
		Input.action_release("handbrake")
		Input.action_release("move_left")
		Input.action_release("move_forward")
		if mode == 0:
			reference = lab.car.global_transform
			assert_eq(lab.camera_follow.yaw, 0.0)
		else:
			assert_almost_eq(lab.car.global_position, reference.origin, Vector3.ONE * 0.025)
			assert_almost_eq(lab.car.global_basis.z, reference.basis.z, Vector3.ONE * 0.025)
			assert_gt(lab.camera_follow.yaw, 0.1)
			assert_lte(lab.camera_follow.lead.length(), 8.001)
			assert_almost_eq(lab.camera.global_position.distance_to(lab.camera_follow.look_target()),
				WorldCameraOffset.length(), 0.002)
		if mode == 2:
			assert_gt(lab.car.speed_kmh(), 5)
			var before: Vector2 = lab.camera_follow.lead
			var yaw_before: float = lab.camera_follow.yaw
			_action("interact")
			assert_true(lab.car.occupied, "failed exit keeps camera actor")
			assert_eq(lab.camera_follow.lead, before)
			assert_eq(lab.camera_follow.yaw, yaw_before)
			# Test exit itself independently of the already verified brakes.
			lab.car.velocity = Vector3.ZERO
			_action("interact")
			assert_false(lab.car.occupied)
			assert_eq(lab.camera_follow.yaw, yaw_before)
			assert_eq(lab.camera_follow.lead, before)
			for i in 360:
				await get_tree().physics_frame
			assert_lt(absf(lab.camera_follow.yaw), 0.01)
			assert_lt(lab.camera_follow.lead.length(), 0.001)


func test_reverse_collision_pause_and_lead_switch_in_real_lab() -> void:
	await _start_open_drive(2, false)
	_lab_key(KEY_H)
	assert_true(lab.camera_follow.lead_enabled)
	_lab_key(KEY_MINUS)
	assert_almost_eq(lab.camera_follow.lead_seconds, 0.75, 0.001)
	# Drive backward from a clear central position.
	lab.car.global_position = Vector3(0, 0.1, 3)
	Input.action_press("move_back")
	for i in 60:
		await get_tree().physics_frame
	Input.action_release("move_back")
	assert_gt(lab.camera_follow.lead.y, 0.3)
	assert_lte(lab.camera_follow.lead.length(), 3.001)
	assert_almost_eq(lab.camera_follow.yaw, 0.0, 0.001)
	_action("pause_game")
	var before: Vector2 = lab.camera_follow.lead
	var position_before: Vector3 = lab.camera.global_position
	await wait_physics_frames(12)
	assert_eq(lab.camera_follow.lead, before)
	assert_eq(lab.camera.global_position, position_before)
	_action("pause_game")
	_lab_key(KEY_H)
	assert_false(lab.camera_follow.lead_enabled)
	assert_eq(lab.camera_follow.lead, before)
	for i in 120:
		await get_tree().physics_frame
	assert_lt(lab.camera_follow.lead.length(), 0.001)
	_action("reset")
	assert_eq(lab.camera_follow.lead, Vector2.ZERO)
	assert_almost_eq(lab.camera_follow.lead_seconds, 0.75, 0.001)
	assert_eq(lab.camera_follow.mode_name(), "Hybrid")

	# Real wall in front of the car; an impact clears tracking confidence.
	await _start_open_drive(2, true)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12, 3, 1)
	shape.shape = box
	wall.add_child(shape)
	lab.add_child(wall)
	wall.global_position = Vector3(0, 1.5, 6)
	await wait_physics_frames(3)
	Input.action_press("move_forward")
	var impact := false
	for i in 110:
		var old_lead: Vector2 = lab.camera_follow.lead
		var old_yaw: float = lab.camera_follow.yaw
		await get_tree().physics_frame
		assert_lte(lab.camera_follow.lead.distance_to(old_lead), lab.camera_follow.LEAD_MAX_RATE / 60.0 + 0.001)
		if lab.car.is_on_wall():
			impact = true
			assert_eq(lab.camera_follow.yaw, old_yaw)
	Input.action_release("move_forward")
	assert_true(impact)
	assert_lt(lab.camera_follow.lead.length(), 0.1)

func test_camera_settings_modal_and_reference_reset() -> void:
	_lab_key(KEY_K)
	assert_true(lab.camera_settings.active)
	assert_true(lab.paused)
	assert_false(lab.player.is_physics_processing())
	lab.camera_settings._mode_changed(2)
	lab.camera_settings._lead_changed(true)
	lab.camera_settings._number_changed(140.0, "drive_rate")
	assert_eq(lab.camera_follow.profile.drive_rate, 140.0)
	assert_eq(lab.camera_mode, 2)
	_action("interact")
	assert_false(lab.car.occupied)
	_lab_key(KEY_ESCAPE)
	assert_false(lab.paused)
	assert_false(lab.camera_settings.active)
	assert_eq(lab.camera_follow.mode, 2)
	assert_true(lab.camera_follow.lead_enabled)
	_lab_key(KEY_K)
	for key in lab.camera_settings.controls:
		assert_false(key.begins_with("foot_"))
	lab.camera_settings._drive_preset()
	_lab_key(KEY_K)
	assert_eq(lab.camera_follow.mode, 2)
	assert_true(lab.camera_follow.lead_enabled)
	assert_eq(lab.camera_follow.profile.drive_rate, 140.0)
	assert_eq(lab.camera_follow.lead_max, 8.0)


func test_aim_is_independent_of_centered_camera_in_lab() -> void:
	lab.camera_follow.reset(lab.player.global_position)
	lab._position_camera()
	var actor: Vector3 = lab.player.global_position + Vector3.UP * lab.player.pistol.SHOT_HEIGHT
	for direction in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD]:
		var mouse: Vector2 = lab.camera.unproject_position(actor + direction * 12.0)
		lab.player._aim_at_screen_position(mouse)
		assert_almost_eq(-lab.player.global_basis.z, direction, Vector3.ONE * 0.001)
		lab.camera_follow.advance_walk(1.0/60.0)
		assert_eq(lab.camera_follow.lead, Vector2.ZERO)
		assert_eq(lab.camera_follow.yaw, 0.0)
		assert_eq(lab.camera_follow.look_target(), lab.camera_follow.center)


func test_exit_automatically_recenters_even_during_walking() -> void:
	await _start_open_drive(2, true)
	lab.car.rotation.y = PI / 2.0
	Input.action_press("move_forward")
	await wait_physics_frames(70)
	Input.action_release("move_forward")
	assert_gt(absf(lab.camera_follow.yaw), 0.6)
	var before: float = lab.camera_follow.yaw
	lab.car.velocity = Vector3.ZERO
	_action("interact")
	assert_false(lab.car.occupied)
	assert_eq(lab.camera_follow.yaw, before)
	Input.action_press("move_forward")
	await wait_physics_frames(30)
	assert_lt(absf(lab.camera_follow.yaw), absf(before))
	Input.action_release("move_forward")
	await wait_physics_frames(300)
	assert_lt(absf(lab.camera_follow.yaw), 0.08)
	assert_lt(lab.camera_follow.lead.length(), 0.02)
	assert_eq(lab.camera_follow.mode, 2)
	assert_true(lab.camera_follow.lead_enabled)
