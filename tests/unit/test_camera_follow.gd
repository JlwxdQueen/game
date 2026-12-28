extends "res://addons/gut/test.gd"

const Follow = preload("res://scripts/presentation/camera_follow.gd")
const Motion = preload("res://scripts/core/character_motion.gd")
const DT := 1.0 / 60.0


func test_static_follow_matches_reference_and_zero_delta() -> void:
	var follow := Follow.new()
	var center := Vector3(3, 0.1, 8)
	follow.reset(center)
	var target := Vector3(-7, 0, -4)
	for hz in [30, 60, 120]:
		follow.reset(center)
		var reference := center
		var delta: float = 1.0 / hz
		for i in hz:
			reference = reference.lerp(target, 1.0 - exp(-7.0 * delta))
			follow.follow_position(target, delta)
			follow.advance_walk(delta)
		assert_eq(follow.center, reference)
		assert_eq(follow.camera_position(), reference + Vector3(0, 26, 18))
		assert_eq(follow.yaw, 0.0)
	var before := follow.center
	follow.follow_position(Vector3.ONE, 0.0)
	assert_eq(follow.center, before)


func test_screen_axes_and_diagonal_at_four_yaws() -> void:
	for i in 4:
		var yaw := i * PI / 2.0
		# Tilt the actual basis, preserving its horizontal right axis.
		var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.95)
		for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2(1, -1).normalized()]:
			var expected := Vector3(direction.x, 0, direction.y).rotated(Vector3.UP, yaw)
			var actual := Motion.screen_to_world(direction, basis)
			assert_almost_eq(actual, Vector2(expected.x, expected.z), Vector2.ONE * 0.0001)
			assert_almost_eq(actual.length(), 1.0, 0.0001)


func test_walking_is_centered_in_every_driving_mode() -> void:
	for hz in [30, 60, 120]:
		for mode in [Follow.Mode.STATIC, Follow.Mode.DYNAMIC, Follow.Mode.HYBRID]:
			var f := Follow.new()
			f.set_mode(mode)
			var dt: float = 1.0 / hz
			f.reset(Vector3.ZERO, PI / 2.0)
			for i in hz * 4:
				f.follow_position(Vector3(sin(i * 0.1), 0, cos(i * 0.1)) * 10, dt)
				f.advance_walk(dt)
				assert_eq(f.yaw, 0.0)
				assert_eq(f.lead, Vector2.ZERO)
				assert_eq(f.look_target(), f.center)


func _forward(yaw: float) -> Vector2:
	return Vector2(-sin(yaw), -cos(yaw))


func test_drive_body_heading_reverse_and_large_slip_at_three_rates() -> void:
	for hz in [30, 60, 120]:
		var dt: float = 1.0 / hz
		var follow := Follow.new()
		follow.set_mode(Follow.Mode.HYBRID)
		follow.reset(Vector3.ZERO, deg_to_rad(170), true)
		var heading := deg_to_rad(-170)
		var forward := _forward(heading)
		for i in hz * 2:
			var before := follow.yaw
			follow.advance_drive(forward, forward * 12.0, false, dt)
			assert_lte(absf(angle_difference(before, follow.yaw)), Follow.DRIVE_MAX_YAW_RATE * dt + 0.00001)
			if i < int(hz * 0.16):
				assert_almost_eq(follow.yaw, deg_to_rad(170), 0.0001)
		assert_almost_eq(angle_difference(follow.yaw, heading), 0.0, 0.002)
		var before := follow.yaw
		for i in hz * 2:
			follow.advance_drive(forward, -forward * 7.0, false, dt)
		assert_almost_eq(angle_difference(before, follow.yaw), 0.0, 0.002, "reverse does not turn the view")
		var side := Vector2(-forward.y, forward.x)
		for i in hz * 2:
			follow.advance_drive(forward, side * 12.0, false, dt)
		assert_almost_eq(angle_difference(follow.yaw, heading), 0.0, 0.002, "90-degree slip is not a camera heading")
		# An actual body U-turn, unlike reversing on the same heading.
		for i in hz * 4:
			follow.advance_drive(-forward, -forward * 12.0, false, dt)
		assert_almost_eq(angle_difference(follow.yaw, heading + PI), 0.0, 0.004)


func test_drive_velocity_correction_is_bounded_and_stop_or_hit_holds_yaw() -> void:
	var follow := Follow.new()
	follow.set_mode(Follow.Mode.DYNAMIC)
	follow.reset(Vector3.ZERO)
	var heading := 0.8
	var forward := _forward(heading)
	var velocity := _forward(heading + deg_to_rad(30)) * 12.0
	for i in 45:
		follow.advance_drive(forward, velocity, false, DT)
	assert_almost_eq(angle_difference(heading, follow.target_yaw), Follow.CORRECTION_CAP * Follow.CORRECTION_WEIGHT, 0.001)
	assert_gt(follow.yaw, 0.2)
	var held := follow.yaw
	for i in 30:
		follow.advance_drive(_forward(-2.0), Vector2.ZERO, false, DT)
	assert_eq(follow.yaw, held)
	for i in 30:
		follow.advance_drive(_forward(-2.0), Vector2(0, -12), true, DT)
	assert_eq(follow.yaw, held, "collision holds even when real speed remains")
	for i in 10:
		follow.advance_drive(_forward(-2.0), _forward(-2.0) * 1.5, false, DT)
	assert_eq(follow.yaw, held, "needs confirmed movement again")
	for i in 180:
		follow.advance_drive(_forward(-2.0), _forward(-2.0) * 6.0, false, DT)
	assert_almost_eq(angle_difference(follow.yaw, -2.0), 0.0, 0.004)


func test_lead_caps_reversal_and_rate_at_three_rates() -> void:
	for hz in [30, 60, 120]:
		var dt: float = 1.0 / hz
		var follow := Follow.new()
		follow.reset(Vector3.ZERO)
		follow.lead_enabled = true
		var forward := Vector2.UP
		follow.set_mode(Follow.Mode.STATIC)
		follow.configure_lead(0.35, 6.0, 3.0)
		# Static with lead enabled: yaw remains zero.
		for velocity: Vector2 in [forward * 4.0, forward * 22.0, -forward * 10.0, Vector2.RIGHT * 20.0]:
			for i in hz * 4:
				var previous := follow.lead
				follow.advance_drive(forward, velocity, false, dt)
				assert_lte(follow.lead.distance_to(previous), Follow.LEAD_MAX_RATE * dt + 0.00001)
				assert_lte(follow.lead.length(), 6.0001)
				assert_eq(follow.yaw, 0.0)
			var expected := Vector2.ZERO
			if velocity.y < 0:
				expected = forward * minf(6.0, absf(velocity.y) * 0.35)
			elif velocity.y > 0:
				expected = -forward * 3.0
			else:
				# Last sign was reverse; sideways lead stays conservative.
				expected = Vector2.RIGHT * 3.0 * Follow.LEAD_SIDE_FRACTION
			assert_almost_eq(follow.lead, expected, Vector2.ONE * 0.002)
		assert_almost_eq(follow.camera_position().y, 26.0, 0.001)
		assert_almost_eq(follow.camera_position().distance_to(follow.look_target()), Follow.OFFSET.length(), 0.001)
		var before := follow.lead
		follow.advance_drive(forward, Vector2.ZERO, false, 0.0)
		assert_eq(follow.lead, before)
		for i in hz * 4:
			follow.advance_drive(forward, Vector2.ZERO, false, dt)
		assert_lt(follow.lead.length(), 0.001)


func test_lead_switches_and_hybrid_exit_returns_without_snap() -> void:
	var follow := Follow.new()
	follow.set_mode(Follow.Mode.HYBRID)
	follow.reset(Vector3(1, 0.1, 2))
	follow.lead_enabled = true
	var heading := 1.0
	for i in 180:
		follow.advance_drive(_forward(heading), _forward(heading) * 20.0, false, DT)
	assert_gt(follow.lead.length(), 5.9)
	var held_yaw := follow.yaw
	var before := follow.lead
	follow.lead_enabled = false
	follow.advance_drive(_forward(heading), _forward(heading) * 20.0, false, DT)
	assert_lt(follow.lead.length(), before.length())
	assert_gt(follow.lead.length(), 5.0)
	assert_lte(follow.lead.distance_to(before), Follow.LEAD_MAX_RATE * DT + 0.00001)
	follow.lead_enabled = true
	for i in 120:
		follow.advance_drive(_forward(heading), _forward(heading) * 20.0, false, DT)
	follow.hold_yaw()
	before = follow.lead
	var exit_yaw := follow.yaw
	follow.advance_walk(DT)
	assert_lt(absf(follow.yaw), absf(exit_yaw))
	assert_lte(absf(angle_difference(exit_yaw, follow.yaw)), deg_to_rad(30.0) * DT + 0.00001)
	assert_lte(follow.lead.distance_to(before), Follow.EXIT_LEAD_RATE * DT + 0.00001)
	for i in 360:
		follow.advance_walk(DT)
	assert_lt(absf(follow.yaw), 0.001)
	assert_almost_eq(angle_difference(held_yaw, exit_yaw), 0.0, 0.002)
	assert_lt(follow.lead.length(), 0.001)
	follow.configure_lead(-1.0, 20.0, 10.0)
	assert_eq(follow.lead_seconds, 0.0)
	assert_eq(follow.lead_max, 8.0)
	assert_eq(follow.lead_reverse_max, 8.0)
	follow.configure_lead(NAN, INF, NAN)
	assert_eq(follow.lead_seconds, Follow.LEAD_DEFAULT_SECONDS)
	assert_eq(follow.lead_max, Follow.LEAD_DEFAULT_MAX)
	assert_eq(follow.lead_reverse_max, Follow.LEAD_DEFAULT_REVERSE)
	follow.reset(Vector3.ZERO)
	assert_eq(follow.lead, Vector2.ZERO)
	assert_eq(follow.yaw, 0.0)
	assert_true(follow.lead_enabled)

func test_config_profile_is_validated_and_reset_is_local() -> void:
	var a := Follow.new()
	var b := Follow.new()
	var p := Follow.Profile.new()
	p.drive_rate = 500.0
	p.lead_max = 2.0
	p.lead_reverse_max = 8.0
	a.set_profile(p)
	assert_eq(a.profile.drive_rate, 180.0)
	assert_eq(a.lead_reverse_max, 2.0)
	assert_eq(b.lead_max, 8.0)
	assert_eq(p.drive_rate, 500.0)
	a.set_mode(Follow.Mode.HYBRID)
	a.lead_enabled = true
	a.reset_reference()
	assert_eq(a.mode, Follow.Mode.STATIC)
	assert_false(a.lead_enabled)
	assert_eq(a.profile.drive_rate, 100.0)
	assert_eq(a.lead_max, 8.0)


func test_approved_driving_preset_is_default_and_restores_exactly() -> void:
	var a := Follow.new()
	assert_eq(a.mode, Follow.Mode.HYBRID)
	assert_true(a.lead_enabled)
	assert_eq(a.lead_seconds, 0.8)
	assert_eq(a.lead_max, 8.0)
	assert_eq(a.lead_reverse_max, 3.0)
	assert_eq(a.profile.drive_rate, 100.0)
	assert_eq(a.profile.drive_smoothing, 5.0)
	assert_eq(a.profile.lead_smoothing, 5.0)
	assert_eq(a.profile.lead_rate, 12.0)
	var b := Follow.new()
	b.set_mode(Follow.Mode.STATIC)
	b.configure_lead(0.35, 6.0, 1.0)
	b.lead_enabled = false
	b.use_driving_preset()
	for i in 240:
		var body := Vector2.UP.rotated(float(i) * 0.01)
		var velocity := body * (14.0 if i < 100 else -5.0)
		var wall := i in range(180, 195)
		a.advance_drive(body, velocity, wall, DT)
		b.advance_drive(body, velocity, wall, DT)
		a.follow_position(Vector3.ONE, DT)
		b.follow_position(Vector3.ONE, DT)
		assert_eq(b.yaw, a.yaw)
		assert_eq(b.lead, a.lead)
		assert_eq(b.center, a.center)


func test_exit_at_three_rates_eases_only_residual_driving_state() -> void:
	for hz in [30, 60, 120]:
		var f := Follow.new()
		var dt: float = 1.0 / hz
		f.reset(Vector3.ZERO, PI - 0.02, true)
		f.lead = Vector2(8, 0)
		var position := f.camera_position()
		f.set_actor_driving(false)
		assert_eq(f.camera_position(), position, "exit has no instantaneous snap")
		f.advance_walk(0.0)
		assert_eq(f.camera_position(), position)
		for i in hz * 12:
			var before_yaw := f.yaw
			var before_lead := f.lead
			f.advance_walk(dt)
			assert_lte(absf(angle_difference(before_yaw, f.yaw)), Follow.EXIT_YAW_RATE * dt + 0.00001)
			assert_lte(f.lead.distance_to(before_lead), Follow.EXIT_LEAD_RATE * dt + 0.00001)
			assert_lte(absf(f.yaw), absf(before_yaw) + 0.00001)
		assert_eq(f.yaw, 0.0)
		assert_eq(f.lead, Vector2.ZERO)
		assert_eq(f.camera_position(), f.center + Follow.OFFSET)
		# Enter again: keep the current transform until the driving filter advances.
		position = f.camera_position()
		f.set_actor_driving(true)
		assert_eq(f.camera_position(), position)
		for i in hz * 3:
			f.advance_drive(Vector2.RIGHT, Vector2.RIGHT * 20, false, dt)
		assert_gt(absf(f.yaw), 1.0)
		assert_gt(f.lead.length(), 7.99)
