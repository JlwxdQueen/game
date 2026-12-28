extends "res://addons/gut/test.gd"

const Player = preload("res://scripts/player.gd")
const Bindings = preload("res://scripts/core/input_bindings.gd")
const Car = preload("res://scripts/car.gd")
const Enemy = preload("res://scripts/enemy.gd")

var arena: Node3D
var player: CharacterBody3D


func before_each() -> void:
	Bindings.configure()
	arena = Node3D.new()
	add_child_autofree(arena)
	_box(Vector3(0, -0.5, 0), Vector3(30, 1, 30))
	player = Player.new()
	arena.add_child(player)
	player.position = Vector3(0, 0.1, 3)


func after_each() -> void:
	for action in ["move_forward", "move_back", "move_left", "move_right", "sprint"]:
		Input.action_release(action)


func _box(at: Vector3, size: Vector3, body: PhysicsBody3D = null) -> PhysicsBody3D:
	if body == null:
		body = StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	arena.add_child(body)
	body.position = at
	return body


func _step(height: float, body: PhysicsBody3D = null) -> PhysicsBody3D:
	return _box(Vector3(0, height / 2.0, 0), Vector3(6, height, 1.8), body)


func _walk(actions: Array, ticks: int, approaching: CharacterBody3D = null) -> float:
	for action in actions:
		Input.action_press(action)
	var max_y := player.position.y
	var limit := Player.RUN_SPEED if actions.has("sprint") else Player.WALK_SPEED
	# Slightly inset capsule: resting contact is allowed, penetration is not.
	var capsule := CapsuleShape3D.new()
	capsule.radius = player.body_shape.radius - 0.01
	capsule.height = player.body_shape.height - 0.02
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.exclude = [player.get_rid()]
	query.collision_mask = player.collision_mask
	for i in ticks:
		if approaching != null:
			approaching.velocity = Vector3(0, -0.1, 2.0)
			approaching.move_and_slide()
		await wait_physics_frames(1)
		max_y = maxf(max_y, player.position.y)
		assert_lte(player.get_motion_feedback().local_velocity.length(), limit + 0.15,
			"no extra horizontal step, tick %d" % i)
		query.transform = Transform3D(Basis.IDENTITY, player.global_position + Vector3.UP * 0.85)
		assert_eq(player.get_world_3d().direct_space_state.intersect_shape(query, 1).size(), 0, "no penetration, tick %d" % i)
	for action in actions:
		Input.action_release(action)
	return max_y


func test_low_step_can_be_crossed_and_descended() -> void:
	_step(0.12)
	await wait_physics_frames(12)
	assert_true(player.is_on_floor())
	var peak := await _walk(["move_forward"], 75)
	assert_lt(player.position.z, -2.0, "0.12 m step is traversable")
	assert_between(peak, 0.10, 0.16)
	assert_almost_eq(player.position.y, 0.0, 0.02, "descended to the ground")


func test_high_step_blocks_player() -> void:
	_step(0.25)
	await wait_physics_frames(12)
	var peak := await _walk(["move_forward"], 60)
	assert_gt(player.position.z, 0.9)
	assert_lt(peak, 0.03)


func test_gap_widths() -> void:
	# Two walls with a 90 cm clear gap.
	for side in [-1, 1]:
		_box(Vector3(side * 2.225, 1, 0), Vector3(3.55, 2, 0.4))
	await wait_physics_frames(12)
	await _walk(["move_forward"], 50)
	assert_lt(player.position.z, -0.7)
	# Reset at a different course: the 65 cm opening is too small.
	for side in [-1, 1]:
		_box(Vector3(8 + side * 2.1625, 1, 0), Vector3(3.675, 2, 0.4))
	player.position = Vector3(8, 0.1, 3)
	player.velocity = Vector3.ZERO
	await wait_physics_frames(12)
	await _walk(["move_forward"], 50)
	assert_gt(player.position.z, 0.2)

func test_oblique_approach_and_return_with_sprint() -> void:
	_step(0.12)
	player.position = Vector3(-2.2, 0.1, 3.0)
	await wait_physics_frames(12)
	var peak := await _walk(["move_forward", "move_right", "sprint"], 62)
	assert_lt(player.position.z, -2.0)
	assert_between(peak, 0.10, 0.16)
	assert_almost_eq(player.position.y, 0.0, 0.02)
	player.position = Vector3(2.2, 0.1, -3.0)
	player.velocity = Vector3.ZERO
	await wait_physics_frames(12)
	peak = await _walk(["move_back", "move_left"], 90)
	assert_gt(player.position.z, 2.0)
	assert_between(peak, 0.10, 0.16)
	assert_almost_eq(player.position.y, 0.0, 0.02)


func test_wall_slide_and_inside_corner_do_not_climb() -> void:
	_box(Vector3(0, 1, 0.5), Vector3(0.3, 2, 7))
	_box(Vector3(-2.5, 1, -2.0), Vector3(5, 2, 0.3))
	player.position = Vector3(-1.2, 0.1, 3)
	await wait_physics_frames(12)
	var peak := await _walk(["move_forward", "move_right"], 42)
	assert_lt(player.position.x, -0.45)
	assert_lt(player.position.z, 1.0, "slides along the wall")
	assert_lt(peak, 0.03)
	peak = await _walk(["move_forward", "move_right"], 55)
	assert_lt(player.position.x, -0.45)
	assert_gt(player.position.z, -1.6, "inside corner blocks movement")
	assert_lt(peak, 0.03)


func test_ceiling_prevents_step_without_penetration() -> void:
	_step(0.12)
	_box(Vector3(0, 1.85, 0.5), Vector3(6, 0.2, 3.0))
	await wait_physics_frames(12)
	var peak := await _walk(["move_forward"], 60)
	assert_gt(player.position.z, 0.9)
	assert_lt(peak, 0.03)


func test_dynamic_low_obstacles_are_not_steps() -> void:
	var rigid := RigidBody3D.new()
	rigid.freeze = true
	_step(0.12, rigid)
	await wait_physics_frames(12)
	var peak := await _walk(["move_forward"], 45)
	assert_gt(player.position.z, 0.9)
	assert_lt(peak, 0.03)
	rigid.queue_free()
	await wait_physics_frames(2)
	_step(0.12, AnimatableBody3D.new())
	player.position = Vector3(0, 0.1, 3)
	player.velocity = Vector3.ZERO
	await wait_physics_frames(12)
	peak = await _walk(["move_forward"], 45)
	assert_gt(player.position.z, 0.9)
	assert_lt(peak, 0.03)


func test_real_car_and_oncoming_character_block_player() -> void:
	var car := Car.new()
	arena.add_child(car)
	car.set_physics_process(false)
	await wait_physics_frames(12)
	var peak := await _walk(["move_forward"], 45)
	assert_gt(player.position.z, 2.25)
	assert_lt(peak, 0.03)
	car.queue_free()
	await wait_physics_frames(2)
	var enemy := Enemy.new()
	arena.add_child(enemy)
	enemy.set_physics_process(false)
	player.position = Vector3(0, 0.1, 3)
	player.velocity = Vector3.ZERO
	await wait_physics_frames(12)
	peak = await _walk(["move_forward"], 45, enemy)
	assert_gt(player.position.z - enemy.position.z, 0.69)
	assert_lt(peak, 0.03)


func test_steep_slope_and_fence_are_not_steps() -> void:
	var slope := _box(Vector3(0, 1.3, 0), Vector3(6, 0.1, 3))
	slope.rotation.x = deg_to_rad(60)
	await wait_physics_frames(12)
	var peak := await _walk(["move_forward"], 60)
	assert_gt(player.position.z, -0.1)
	assert_lt(peak, 0.16)
	slope.queue_free()
	await wait_physics_frames(2)
	_box(Vector3(0, 0.7, 0), Vector3(6, 1.4, 0.12))
	player.position = Vector3(0, 0.1, 3)
	player.velocity = Vector3.ZERO
	await wait_physics_frames(12)
	peak = await _walk(["move_forward"], 60)
	assert_gt(player.position.z, 0.25)
	assert_lt(peak, 0.03)


func test_airborne_probe_refuses_and_grounded_probe_does_not_mutate() -> void:
	var Step = preload("res://scripts/core/character_step.gd")
	_step(0.12)
	await wait_physics_frames(12)
	player.position = Vector3(0, 0.5, 1.18)
	player.velocity = Vector3.ZERO
	await wait_physics_frames(2)
	assert_false(player.is_on_floor())
	assert_eq(Step.lift_for(player, Vector3(0, 0, -0.1)), 0.0)
	player.position = Vector3(0, 0.1, 1.18)
	player.velocity = Vector3.ZERO
	await wait_physics_frames(12)
	assert_true(player.is_on_floor())
	var before := player.global_transform
	var velocity_before := player.velocity
	assert_gt(Step.lift_for(player, Vector3(0, 0, -0.1)), 0.0)
	assert_eq(player.global_transform, before)
	assert_eq(player.velocity, velocity_before)

func test_low_step_restart_at_lip_does_not_stick() -> void:
	_step(0.12)
	player.position = Vector3(0, 0.1, 1.18)
	await wait_physics_frames(12)
	assert_true(player.is_on_floor())
	var peak := await _walk(["move_forward"], 55)
	assert_lt(player.position.z, -1.5)
	assert_between(peak, 0.10, 0.16)
	assert_almost_eq(player.position.y, 0.0, 0.02)
