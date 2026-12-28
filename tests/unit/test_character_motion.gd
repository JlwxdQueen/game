extends "res://addons/gut/test.gd"

const Player = preload("res://scripts/player.gd")
const Bindings = preload("res://scripts/core/input_bindings.gd")
const Motion = preload("res://scripts/core/character_motion.gd")
const EPSILON := 0.0001
const DIRECTIONS := [
	["move_forward"], ["move_forward", "move_right"], ["move_right"],
	["move_back", "move_right"], ["move_back"], ["move_back", "move_left"],
	["move_left"], ["move_forward", "move_left"],
]
const ACTIONS := ["move_forward", "move_back", "move_left", "move_right", "sprint"]


func before_each() -> void:
	Bindings.configure()


func after_each() -> void:
	for action in ACTIONS:
		Input.action_release(action)


func test_player_first_tick_acceleration_is_equal_in_eight_directions() -> void:
	var player = Player.new()
	add_child_autofree(player)
	player.set_physics_process(false)
	var delta := 1.0 / 60.0
	for actions in DIRECTIONS:
		player.velocity = Vector3.ZERO
		for action in actions:
			Input.action_press(action)
		player._physics_process(delta)
		var horizontal := Vector2(player.velocity.x, player.velocity.z)
		assert_almost_eq(horizontal.length(), Player.ACCELERATION * delta, 0.0001,
			"first tick: %s" % str(actions))
		for action in actions:
			Input.action_release(action)


func test_acceleration_stop_and_reversal_across_eight_directions_and_three_tick_rates() -> void:
	for hz in [30, 60, 120]:
		var delta: float = 1.0 / hz
		for i in 8:
			var direction := Vector2.RIGHT.rotated(i * TAU / 8.0)
			var velocity := Vector2.ZERO
			for tick in range(1, hz + 1):
				velocity = Motion.step(velocity, direction, Player.WALK_SPEED,
					Player.ACCELERATION, Player.BRAKING, delta)
				var expected := minf(Player.WALK_SPEED, tick * delta * Player.ACCELERATION)
				assert_almost_eq(velocity.length(), expected, EPSILON)
				assert_almost_eq(velocity.dot(direction), expected, EPSILON)
				if velocity.is_equal_approx(direction * Player.WALK_SPEED):
					assert_lte(tick * delta, 0.20 + EPSILON)
					break
			assert_almost_eq(velocity.length(), Player.WALK_SPEED, EPSILON)

			var reversing := velocity
			var crossed := false
			for tick in range(1, hz + 1):
				reversing = Motion.step(reversing, -direction, Player.WALK_SPEED,
					Player.ACCELERATION, Player.BRAKING, delta)
				if not crossed and reversing.dot(direction) <= 0.0:
					assert_lte(tick * delta, 0.21 + EPSILON)
					crossed = true
				if reversing.is_equal_approx(-direction * Player.WALK_SPEED):
					break
			assert_true(crossed)
			assert_almost_eq(reversing.dot(direction), -Player.WALK_SPEED, EPSILON)

			for tick in range(1, hz + 1):
				velocity = Motion.step(velocity, Vector2.ZERO, Player.WALK_SPEED,
					Player.ACCELERATION, Player.BRAKING, delta)
				assert_almost_eq(velocity.length(),
					maxf(0.0, Player.WALK_SPEED - tick * delta * Player.BRAKING), EPSILON)
				if velocity == Vector2.ZERO:
					assert_lte(tick * delta, 0.20 + EPSILON)
					break
			assert_eq(velocity, Vector2.ZERO)


func test_shift_release_reduces_speed_smoothly_at_three_tick_rates() -> void:
	for hz in [30, 60, 120]:
		var delta: float = 1.0 / hz
		for i in 8:
			var direction := Vector2.RIGHT.rotated(i * TAU / 8.0)
			var velocity := Vector2.ZERO
			for tick in range(1, hz + 1):
				velocity = Motion.step(velocity, direction, Player.RUN_SPEED,
					Player.ACCELERATION, Player.BRAKING, delta)
				assert_almost_eq(velocity.length(),
					minf(Player.RUN_SPEED, tick * delta * Player.ACCELERATION), EPSILON)
				if velocity.is_equal_approx(direction * Player.RUN_SPEED):
					break
			assert_almost_eq(velocity.length(), Player.RUN_SPEED, EPSILON)
			for tick in range(1, hz + 1):
				velocity = Motion.step(velocity, direction, Player.WALK_SPEED,
					Player.ACCELERATION, Player.BRAKING, delta)
				assert_almost_eq(velocity.dot(direction),
					maxf(Player.WALK_SPEED, Player.RUN_SPEED - tick * delta * Player.BRAKING), EPSILON)
				if velocity.is_equal_approx(direction * Player.WALK_SPEED):
					break
			assert_almost_eq(velocity.length(), Player.WALK_SPEED, EPSILON)


func test_motion_respects_partial_input_and_separate_braking_rate() -> void:
	assert_eq(Motion.step(Vector2.ZERO, Vector2(0.5, 0), 6.0, 32.0, 16.0, 1.0), Vector2(3, 0))
	assert_almost_eq(Motion.step(Vector2.ZERO, Vector2(1, 1), 6.0, 32.0, 16.0, 1.0).length(),
		6.0, EPSILON)
	assert_eq(Motion.step(Vector2(6, 0), Vector2.ZERO, 6.0, 32.0, 16.0, 0.125), Vector2(4, 0))
	assert_eq(Motion.step(Vector2(6, 0), Vector2.LEFT, 6.0, 32.0, 16.0, 0.125), Vector2(4, 0))
	assert_eq(Motion.step(Vector2(6, 0), Vector2.LEFT, 6.0, 32.0, 16.0, 0.0), Vector2(6, 0))

func test_player_shift_release_and_reverse_use_horizontal_velocity() -> void:
	var player = Player.new()
	add_child_autofree(player)
	player.set_physics_process(false)
	var delta := 1.0 / 60.0
	Input.action_press("move_forward")
	Input.action_press("move_right")
	Input.action_press("sprint")
	for tick in 30:
		player._physics_process(delta)
	assert_almost_eq(Vector2(player.velocity.x, player.velocity.z).length(), Player.RUN_SPEED, EPSILON)
	Input.action_release("sprint")
	player._physics_process(delta)
	assert_almost_eq(Vector2(player.velocity.x, player.velocity.z).length(),
		Player.RUN_SPEED - Player.BRAKING * delta, EPSILON)
	for tick in 12:
		player._physics_process(delta)
	assert_almost_eq(Vector2(player.velocity.x, player.velocity.z).length(), Player.WALK_SPEED, EPSILON)
	Input.action_release("move_forward")
	Input.action_release("move_right")
	Input.action_press("move_back")
	Input.action_press("move_left")
	for tick in 12:
		player._physics_process(delta)
	assert_gt(Vector2(player.velocity.x, player.velocity.z).dot(Vector2(-1, 1).normalized()), 0.0)
	for action in ACTIONS:
		Input.action_release(action)
	for tick in 12:
		player._physics_process(delta)
	assert_eq(Vector2(player.velocity.x, player.velocity.z), Vector2.ZERO)
