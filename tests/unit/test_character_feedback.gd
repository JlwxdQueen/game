extends "res://addons/gut/test.gd"

const Bindings = preload("res://scripts/core/input_bindings.gd")
const DELTA := 1.0 / 60.0
const EPSILON := 0.001
const ACTIONS := ["move_forward", "move_back", "move_left", "move_right"]

# Deterministic cursor in headless mode; the production camera ray and
# shot-height plane are still used by the real Player physics tick.
class AimedPlayer extends "res://scripts/player.gd":
	var cursor: Vector2

	func aim_at_mouse() -> void:
		_aim_at_screen_position(cursor)


var player: AimedPlayer
var camera: Camera3D


func before_each() -> void:
	Bindings.configure()
	var floor_body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(80, 1, 80)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	floor_body.add_child(collider)
	floor_body.position.y = -0.5
	add_child_autofree(floor_body)
	player = AimedPlayer.new()
	player.position.y = 0.1
	add_child_autofree(player)
	camera = Camera3D.new()
	add_child_autofree(camera)
	camera.position = Vector3(0, 26, 18)
	camera.look_at(Vector3.ZERO)
	await wait_physics_frames(10)
	player.set_physics_process(false)
	assert_true(player.is_on_floor())


func after_each() -> void:
	for action in ACTIONS:
		Input.action_release(action)


func _aim_at_yaw(yaw: float) -> void:
	var direction := Vector3.FORWARD.rotated(Vector3.UP, yaw)
	player.cursor = camera.unproject_position(player.global_position + Vector3.UP * 1.05 + direction * 5.0)


func _assert_still() -> void:
	var feedback := player.get_motion_feedback()
	assert_eq(feedback.local_velocity, Vector2.ZERO)
	assert_eq(feedback.yaw_delta, 0.0)


func test_actual_local_velocity_has_four_correct_signs_with_rotated_view() -> void:
	# Facing west (-X): world -X forward, +X back, -Z right, +Z left.
	player.rotation.y = PI / 2.0
	for entry in [
		["move_left", Vector2(0, -1)],
		["move_right", Vector2(0, 1)],
		["move_forward", Vector2(1, 0)],
		["move_back", Vector2(-1, 0)],
	]:
		player.velocity = Vector3.ZERO
		Input.action_press(entry[0])
		var start := player.global_position
		player._physics_process(DELTA)
		var displacement := player.global_position - start
		var distance := Vector2(displacement.x, displacement.z).length() / DELTA
		var local: Vector2 = player.get_motion_feedback().local_velocity
		assert_gt(distance, 0.0)
		assert_almost_eq(local, entry[1] * distance, Vector2.ONE * EPSILON, entry[0])
		assert_almost_eq(player.get_motion_feedback().facing, Vector2(-1, 0), Vector2.ONE * EPSILON)
		Input.action_release(entry[0])


func test_turn_in_place_wraps_and_cursor_near_center_does_not_turn() -> void:
	player.camera = camera
	player.rotation.y = PI - 0.04
	_aim_at_yaw(-PI + 0.04)
	player._physics_process(DELTA)
	var feedback := player.get_motion_feedback()
	assert_almost_eq(feedback.yaw_delta, 0.08, EPSILON)
	assert_almost_eq(feedback.local_velocity, Vector2.ZERO, Vector2.ONE * EPSILON)
	var aim_yaw := player.global_rotation.y
	_aim_at_yaw(PI - 0.04)
	player._physics_process(DELTA)
	assert_almost_eq(player.get_motion_feedback().yaw_delta, -0.08, EPSILON)
	assert_almost_eq(angle_difference(aim_yaw, player.global_rotation.y), -0.08, EPSILON)

	var before := player.global_rotation.y
	# Point within the original squared distance threshold (0.05).
	player.cursor = camera.unproject_position(player.global_position + Vector3.UP * 1.05 + Vector3(0.1, 0, 0))
	player._physics_process(DELTA)
	assert_almost_eq(angle_difference(before, player.global_rotation.y), 0.0, EPSILON)
	_assert_still()


func test_velocity_uses_new_facing_in_same_tick_as_mouse_aim() -> void:
	player.camera = camera
	player.rotation.y = 0.0
	Input.action_press("move_forward")
	_aim_at_yaw(PI / 2.0)
	player._physics_process(DELTA)
	var feedback := player.get_motion_feedback()
	assert_almost_eq(feedback.yaw_delta, PI / 2.0, 0.03)
	assert_gt(feedback.local_velocity.x, 0.4)
	assert_almost_eq(feedback.local_velocity.y, 0.0, 0.02)


func test_zero_delta_teleport_restore_and_driving_clear_sample() -> void:
	Input.action_press("move_forward")
	player._physics_process(DELTA)
	assert_gt(player.get_motion_feedback().local_velocity.length(), 0.0)
	player._physics_process(0.0)
	_assert_still()
	player._physics_process(DELTA)
	assert_gt(player.get_motion_feedback().local_velocity.length(), 0.0)

	player.global_position += Vector3(15, 0, 15)
	player.velocity = Vector3.ZERO
	player.reset_motion_feedback()
	_assert_still()
	player._physics_process(DELTA)
	assert_between(player.get_motion_feedback().local_velocity.length(), 0.4, 0.7)

	player.set_driving(true)
	_assert_still()
	assert_true(player.get_motion_feedback().driving)
	player._physics_process(DELTA)
	_assert_still()
	player.set_driving(false)
	_assert_still()
	assert_false(player.get_motion_feedback().driving)
	player._physics_process(DELTA)
	player.take_damage(10)
	assert_true(player.get_motion_feedback().hurt)
	player.take_damage(100)
	_assert_still()
	assert_true(player.get_motion_feedback().dead)
	player.restore_health()
	_assert_still()
	assert_false(player.get_motion_feedback().dead)
	assert_false(player.get_motion_feedback().hurt)


func test_real_player_screen_motion_and_mouse_ray_at_four_camera_yaws() -> void:
	player.camera = camera
	player.screen_relative_movement = true
	for i in 4:
		var yaw := i * PI / 2.0
		for entry in [
			[["move_forward"], Vector2.UP], [["move_back"], Vector2.DOWN],
			[["move_left"], Vector2.LEFT], [["move_right"], Vector2.RIGHT],
			[["move_forward", "move_right"], Vector2(1, -1).normalized()],
		]:
			player.global_position = Vector3(0, 0.01, 0)
			player.velocity = Vector3.ZERO
			camera.global_position = Vector3(0, 26, 18).rotated(Vector3.UP, yaw)
			camera.look_at(Vector3.ZERO)
			# Same noncentral pixel for every camera yaw.
			player.cursor = camera.unproject_position(Vector3(2, 1.05, -4).rotated(Vector3.UP, yaw))
			for action in entry[0]:
				Input.action_press(action)
			player._physics_process(DELTA)
			var expected := Vector3(entry[1].x, 0, entry[1].y).rotated(Vector3.UP, yaw) * player.ACCELERATION * DELTA
			assert_almost_eq(player.get_world_motion_velocity(), Vector2(expected.x, expected.z), Vector2.ONE * 0.003)
			assert_almost_eq(player.get_motion_feedback().local_velocity.length(), player.ACCELERATION * DELTA, 0.003)
			var point: Vector3 = Plane(Vector3.UP, player.global_position.y + player.PistolScript.SHOT_HEIGHT).intersects_ray(
				camera.project_ray_origin(player.cursor), camera.project_ray_normal(player.cursor))
			var direction := point - player.global_position
			direction.y = 0.0
			assert_almost_eq(-player.global_basis.z, direction.normalized(), Vector3.ONE * 0.002)
			for action in entry[0]:
				Input.action_release(action)
