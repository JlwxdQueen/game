extends "res://addons/gut/test.gd"

const Car = preload("res://scripts/car.gd")
const InputBindings = preload("res://scripts/core/input_bindings.gd")
const ACTIONS := ["move_forward", "move_back", "move_left", "move_right", "handbrake"]

var yard: Node3D
var car: Car


func before_each() -> void:
	InputBindings.configure()
	yard = Node3D.new()
	add_child_autofree(yard)
	_box(Vector3(0, -0.5, 0), Vector3(300, 1, 300))
	car = Car.new()
	yard.add_child(car)
	car.global_position = Vector3(0, 0.1, 0)
	car.occupied = true
	await wait_physics_frames(30)


func after_each() -> void:
	for action in ACTIONS:
		Input.action_release(action)


func _box(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	yard.add_child(body)
	body.global_position = at


func test_front_steering_traces_rear_axle_arc_and_reverses() -> void:
	Input.action_press("move_left")
	await wait_physics_frames(30)
	assert_gt(car.steering_angle, 0.5)
	assert_almost_eq(car.rotation.y, 0.0, 0.001, "steering at rest does not spin the body")
	Input.action_press("move_forward")
	await wait_physics_frames(48)
	assert_gt(car.rotation.y, 0.2)
	var rear_before := car.global_transform * Vector3(0, 0, Car.REAR_AXLE)
	var yaw_before := car.rotation.y
	await wait_physics_frames(1)
	var rear_after := car.global_transform * Vector3(0, 0, Car.REAR_AXLE)
	var mid_right := Vector3.RIGHT.rotated(Vector3.UP, (yaw_before + car.rotation.y) * 0.5)
	assert_almost_eq((rear_after - rear_before).dot(mid_right), 0.0, 0.025, "rear axle follows the tangent")
	Input.action_release("move_forward")
	Input.action_release("move_left")
	car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0))
	car.reset_motion()
	await wait_physics_frames(20)
	Input.action_press("move_back")
	Input.action_press("move_left")
	await wait_physics_frames(48)
	assert_lt(car.rotation.y, -0.2, "same steering reverses curvature in reverse")
	assert_lt(car.velocity.dot(-car.global_basis.z), 0.0)


func test_diagonal_curb_descent_contacts_each_wheel_and_settles() -> void:
	_box(Vector3(0, 0.09, -5), Vector3(12, 0.18, 10))
	car.global_transform = Transform3D(Basis(Vector3.UP, PI + 0.35), Vector3(0, 0.18, -3.2))
	car.reset_motion()
	await wait_physics_frames(40)
	assert_true(car.wheel_contact.all(func(contact): return contact))
	assert_almost_eq(car.global_position.y, 0.18, 0.02)
	for height in car.wheel_ground:
		assert_almost_eq(height, 0.18, 0.01)
	Input.action_press("move_forward")
	var one_down := false
	var two_down := false
	var three_down := false
	var max_tilt := 0.0
	for tick in 95:
		await wait_physics_frames(1)
		var lower := 0
		for height in car.wheel_ground:
			if height < 0.06:
				lower += 1
		one_down = one_down or lower == 1
		two_down = two_down or lower == 2
		three_down = three_down or lower == 3
		max_tilt = maxf(max_tilt, absf(car.get_node("Visual").rotation.x) + absf(car.get_node("Visual").rotation.z))
		assert_true(car.has_wheel_support())
		if lower == 4:
			break
	Input.action_release("move_forward")
	assert_true(one_down, "the first tire leaves the curb alone")
	assert_true(two_down, "front and rear axle contacts differ")
	assert_true(three_down, "the last tire leaves independently")
	assert_gt(max_tilt, 0.035)
	assert_lt(max_tilt, 0.32)
	await wait_physics_frames(60)
	assert_almost_eq(car.global_position.y, 0.0, 0.02)
	for i in car.wheels.size():
		assert_almost_eq(car.wheels[i].global_position.y, 0.34, 0.025)
	assert_almost_eq(car.get_node("Visual").rotation, Vector3.ZERO, Vector3.ONE * 0.025)


func test_chassis_still_stops_at_high_obstacle_and_reset_clears_lean() -> void:
	_box(Vector3(0, 0.75, -9), Vector3(15, 1.5, 1))
	Input.action_press("move_forward")
	await wait_physics_frames(100)
	Input.action_release("move_forward")
	assert_gt(car.global_position.z, -6.1)
	assert_lt(car.speed_kmh(), 4)
	car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0))
	car.reset_motion()
	assert_eq(car.velocity, Vector3.ZERO)
	assert_eq(car.steering_angle, 0.0)
	assert_eq(car.get_node("Visual").rotation, Vector3.ZERO)
	for i in car.wheels.size():
		assert_eq(car.wheels[i].position, car.wheel_rest[i])


func _horizontal_speed() -> float:
	return Vector2(car.velocity.x, car.velocity.z).length()


func test_forward_acceleration_is_progressive() -> void:
	Input.action_press("move_forward")
	var speeds: Array[float] = []
	var reached_top := -1.0
	for tick in 600:
		await get_tree().physics_frame
		var elapsed := float(tick + 1) / Engine.physics_ticks_per_second
		if (tick + 1) % Engine.physics_ticks_per_second == 0:
			speeds.append(_horizontal_speed())
		if _horizontal_speed() >= Car.MAX_FORWARD_SPEED - 0.2:
			reached_top = elapsed
			break
	Input.action_release("move_forward")
	print("Acceleration m/s after each second: ", speeds, "; near top at ", reached_top, "s")
	assert_gt(speeds.size(), 3, "top speed must not be reached in the first few seconds")
	assert_between(speeds[0], 5.0, 7.5, "responsive launch, without a jump")
	if speeds.size() >= 4:
		assert_gt(speeds[1] - speeds[0], speeds[3] - speeds[2], "acceleration falls at higher speed")
	assert_between(reached_top, 5.5, 9.0, "near top speed is reached gradually")
	assert_lte(_horizontal_speed(), Car.MAX_FORWARD_SPEED + 0.01)


func test_handbrake_with_throttle_and_steering_cannot_add_speed() -> void:
	for steering_action in ["move_left", "move_right", ""]:
		car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0))
		car.reset_motion()
		await wait_physics_frames(15)
		car.velocity = Vector3(0, 0, -14.0)
		Input.action_press("move_forward")
		Input.action_press("handbrake")
		if not steering_action.is_empty():
			Input.action_press(steering_action)
		var max_gain := 0.0
		var peak := _horizontal_speed()
		var start_speed := peak
		var max_slip := 0.0
		for tick in 60:
			var before := _horizontal_speed()
			await get_tree().physics_frame
			var after := _horizontal_speed()
			max_gain = maxf(max_gain, after - before)
			peak = maxf(peak, after)
			var horizontal := Vector3(car.velocity.x, 0, car.velocity.z)
			if horizontal.length() > 0.1:
				max_slip = maxf(max_slip, absf(horizontal.angle_to(-car.global_basis.z)))
		print("Handbrake ", steering_action, ": start ", start_speed, " peak ", peak,
			" end ", _horizontal_speed(), " max slip ", rad_to_deg(max_slip))
		assert_lte(max_gain, 0.01, "handbrake must never produce a positive speed impulse")
		assert_lt(_horizontal_speed(), start_speed - 2.0, "handbrake sheds speed even with throttle")
		if not steering_action.is_empty():
			assert_gt(absf(car.rotation.y), 0.25, "steering still changes heading")
			assert_between(max_slip, 0.15, 1.55, "momentum and heading differ during a controllable slide")
			Input.action_release(steering_action)
		Input.action_release("handbrake")
		Input.action_release("move_forward")


func test_handbrake_at_rest_does_not_launch_and_release_accelerates_gradually() -> void:
	Input.action_press("move_forward")
	Input.action_press("move_left")
	Input.action_press("handbrake")
	await wait_physics_frames(30)
	assert_lt(_horizontal_speed(), 0.05, "gas and handbrake from rest do not launch the car")
	assert_almost_eq(car.rotation.y, 0.0, 0.01)
	Input.action_release("handbrake")
	var before := _horizontal_speed()
	await get_tree().physics_frame
	assert_lte(_horizontal_speed() - before, 0.15)
	await wait_physics_frames(30)
	assert_gt(_horizontal_speed(), 1.0)


func test_drift_release_recovers_grip_without_boost_or_heading_snap() -> void:
	car.velocity = Vector3(0, 0, -16.0)
	Input.action_press("move_forward")
	Input.action_press("move_left")
	Input.action_press("handbrake")
	for tick in 36:
		await get_tree().physics_frame
	var before_release := _horizontal_speed()
	var velocity_before := Vector3(car.velocity.x, 0, car.velocity.z)
	var slip_before := velocity_before.angle_to(-car.global_basis.z)
	assert_gt(slip_before, 0.2)
	Input.action_release("handbrake")
	Input.action_release("move_left")
	var max_gain := 0.0
	var max_direction_step := 0.0
	for tick in 60:
		var old_momentum := Vector3(car.velocity.x, 0, car.velocity.z)
		await get_tree().physics_frame
		var new_momentum := Vector3(car.velocity.x, 0, car.velocity.z)
		max_gain = maxf(max_gain, new_momentum.length() - old_momentum.length())
		if minf(old_momentum.length(), new_momentum.length()) > 0.5:
			max_direction_step = maxf(max_direction_step, old_momentum.angle_to(new_momentum))
	var slip_after := Vector3(car.velocity.x, 0, car.velocity.z).angle_to(-car.global_basis.z)
	print("Drift recovery: ", rad_to_deg(slip_before), " -> ", rad_to_deg(slip_after),
		" degrees; speed ", before_release, " -> ", _horizontal_speed(), " m/s")
	assert_lte(max_gain, 0.15, "release does not create an acceleration spike")
	assert_lte(max_direction_step, 0.15, "release does not snap momentum to the body")
	assert_lt(slip_after, 0.10, "normal grip returns without a permanent side slide")


func test_reverse_handbrake_does_not_accelerate_and_reset_clears_slide() -> void:
	car.velocity = Vector3(0, 0, 6.0)
	Input.action_press("move_back")
	Input.action_press("move_left")
	Input.action_press("handbrake")
	for tick in 30:
		await get_tree().physics_frame
	assert_lt(_horizontal_speed(), 5.0)
	assert_lt(car.rotation.y, -0.15)
	assert_gt(car._slide_recovery, 0.9)
	car.reset_motion()
	assert_eq(car._slide_recovery, 0.0)
	assert_eq(car.velocity, Vector3.ZERO)
