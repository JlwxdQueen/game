extends "res://addons/gut/test.gd"

const Enemy = preload("res://scripts/enemy.gd")

class Actor extends CharacterBody3D:
	var dead := false
	var driving := false
	var health := 100
	func take_damage(amount: int) -> void:
		health -= amount

var arena: Node3D
var enemy: CharacterBody3D
var player: Actor


func box(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	arena.add_child(body)
	body.position = at
	return body


func before_each() -> void:
	arena = Node3D.new()
	add_child(arena)
	box(Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	player = Actor.new()
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.36
	capsule.height = 1.7
	collider.shape = capsule
	collider.position.y = 0.85
	player.add_child(collider)
	arena.add_child(player)
	player.position = Vector3(5, 0.1, 0)
	enemy = Enemy.new()
	arena.add_child(enemy)
	enemy.position = Vector3(-5, 0.1, 0)
	enemy.player = player
	enemy.set_physics_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame


func after_each() -> void:
	arena.queue_free()
	await get_tree().process_frame


func test_seen_player_is_pursued_around_cover_and_shot_requires_fresh_aim() -> void:
	enemy._physics_process(1.0 / 60.0)
	assert_true(enemy.has_last_seen)
	box(Vector3(0, 1.5, 0), Vector3(2, 3, 6))
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_false(enemy.has_line_of_sight())
	var moved_around := false
	var regained_sight := false
	for i in 360:
		enemy._physics_process(1.0 / 60.0)
		moved_around = moved_around or absf(enemy.position.z) > 3.5
		if enemy.has_line_of_sight():
			regained_sight = true
			break
		assert_false(enemy.aiming)
		await get_tree().physics_frame
	assert_true(moved_around, "enemy walks around the collider")
	assert_true(regained_sight, "enemy reacquires player beyond cover")
	assert_eq(player.health, 100, "cover blocks damage throughout pursuit")
	enemy._physics_process(1.0 / 60.0)
	assert_true(enemy.aiming)
	assert_almost_eq(enemy.aim_remaining, enemy.AIM_SECONDS, 0.001)


func test_alert_without_sighting_does_not_reveal_hidden_player() -> void:
	box(Vector3(0, 1.5, 0), Vector3(2, 3, 6))
	await get_tree().physics_frame
	await get_tree().physics_frame
	enemy.take_damage(1)
	var start := enemy.position
	for i in 10:
		enemy._physics_process(1.0 / 60.0)
		await get_tree().physics_frame
	assert_false(enemy.has_last_seen)
	assert_almost_eq(enemy.position.x, start.x, 0.01)
	assert_almost_eq(enemy.position.z, start.z, 0.01)
	assert_eq(player.health, 100)


func test_hidden_movement_does_not_update_memory_and_reset_clears_it() -> void:
	enemy._physics_process(1.0 / 60.0)
	var seen: Vector3 = enemy.last_seen
	box(Vector3(0, 1.5, 0), Vector3(2, 3, 6))
	player.position.z = 2
	await get_tree().physics_frame
	await get_tree().physics_frame
	enemy._physics_process(1.0 / 60.0)
	assert_eq(enemy.last_seen, seen)
	assert_false(enemy.aiming)
	var saved: Dictionary = enemy.snapshot()
	enemy.reset_enemy(enemy.global_transform)
	assert_false(enemy.has_last_seen)
	assert_false(enemy.navigation.planned)
	enemy.restore(saved)
	assert_true(enemy.has_last_seen)
	assert_eq(enemy.last_seen, seen)
	assert_false(enemy.navigation.planned, "path is rebuilt from current physics after restore")
	enemy._physics_process(1.0 / 60.0)
	assert_true(enemy.navigation.planned)
	assert_gt(enemy.velocity.length(), 0.1, "restored pursuit resumes")
	saved.erase("last_seen")
	saved.erase("has_last_seen")
	enemy.restore(saved)
	assert_false(enemy.has_last_seen, "old checkpoint remains valid")


func test_unreachable_memory_stops_without_partial_path_through_wall() -> void:
	box(Vector3(0, 1.5, 0), Vector3(2, 3, 40))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var direction: Vector3 = enemy.navigation.direction(enemy, player.position, player)
	assert_eq(direction, Vector3.ZERO)
	assert_true(enemy.navigation.path.is_empty())


func test_arrival_does_not_follow_player_beyond_last_seen_position() -> void:
	enemy.alerted = true
	enemy.has_last_seen = true
	enemy.last_seen = enemy.position
	player.position = Vector3(30, 0.1, 0)
	await get_tree().physics_frame
	enemy._physics_process(1.0 / 60.0)
	assert_almost_eq(enemy.velocity.x, 0.0, 0.001)
	assert_almost_eq(enemy.velocity.z, 0.0, 0.001)
	assert_false(enemy.aiming)


func test_driving_and_dead_player_do_not_trigger_pursuit() -> void:
	enemy._physics_process(1.0 / 60.0)
	box(Vector3(0, 1.5, 0), Vector3(2, 3, 6))
	await get_tree().physics_frame
	await get_tree().physics_frame
	for driving in [true, false]:
		player.driving = driving
		player.dead = not driving
		enemy._physics_process(1.0 / 60.0)
		assert_almost_eq(enemy.velocity.x, 0.0, 0.001)
		assert_almost_eq(enemy.velocity.z, 0.0, 0.001)
		assert_false(enemy.aiming)


func remember_position_and_hide_player() -> Vector3:
	var goal := player.position
	enemy.alerted = true
	enemy.has_last_seen = true
	enemy.last_seen = goal
	player.position = Vector3(30, 0.1, 0)
	return goal


func pursue_for_frames(frames: int) -> void:
	for i in frames:
		enemy._physics_process(1.0 / 60.0)
		await get_tree().physics_frame


func test_new_obstacle_replans_pursuit_without_revealing_hidden_player() -> void:
	var goal := remember_position_and_hide_player()
	await get_tree().physics_frame
	await pursue_for_frames(15)
	# A vehicle-sized obstacle enters an already planned, initially clear route.
	box(Vector3(0, 1.5, 0), Vector3(2, 3, 6))
	await get_tree().physics_frame
	await get_tree().physics_frame
	await pursue_for_frames(420)
	assert_lt(enemy.position.distance_to(goal), 0.8, "enemy bypasses the new obstacle")
	assert_eq(enemy.last_seen, goal, "replanning uses memory, not hidden movement")
	assert_false(enemy.aiming)
	assert_eq(player.health, 100)


func test_unreachable_pursuit_resumes_when_passage_opens() -> void:
	var goal := remember_position_and_hide_player()
	var barrier := box(Vector3(0, 1.5, 0), Vector3(2, 3, 40))
	await get_tree().physics_frame
	await get_tree().physics_frame
	await pursue_for_frames(60)
	assert_almost_eq(enemy.position.x, -5.0, 0.05, "sealed route stays impassable")
	barrier.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	await pursue_for_frames(300)
	assert_lt(enemy.position.distance_to(goal), 0.8, "enemy resumes after the obstacle leaves")
	var arrived := enemy.position
	await pursue_for_frames(90)
	assert_lt(enemy.position.distance_to(arrived), 0.05, "arrival ends pursuit at remembered position")
	assert_eq(enemy.last_seen, goal)


func test_replanning_next_to_wall_never_opens_blocked_cells() -> void:
	var goal := remember_position_and_hide_player()
	enemy.position.x = -1.4
	var barrier := box(Vector3(0, 1.5, 0), Vector3(2, 3, 40))
	await get_tree().physics_frame
	await get_tree().physics_frame
	await pursue_for_frames(120)
	assert_lt(enemy.position.x, -1.3, "near-wall start cannot connect through the wall")
	assert_true(enemy.navigation.path.is_empty(), "no partial path crosses a sealed barrier")
	barrier.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	await pursue_for_frames(240)
	assert_lt(enemy.position.distance_to(goal), 0.8, "retry still resumes after removal")


func test_long_detour_reaches_memory_through_only_open_end() -> void:
	var goal := remember_position_and_hide_player()
	player.position.x = 35
	# Near end at z=-9, far end outside even the expanded search.
	box(Vector3(0, 1.5, 6), Vector3(2, 3, 30))
	await get_tree().physics_frame
	await get_tree().physics_frame
	await pursue_for_frames(1)
	assert_false(enemy.navigation.path.is_empty(), "route extends beyond the local grid")
	if enemy.navigation.path.is_empty():
		return
	var crossed := false
	for i in 660:
		if absf(enemy.position.x) < 1:
			crossed = true
			assert_lt(enemy.position.z, -9.3)
		if enemy.position.distance_to(goal) < 0.6:
			break
		await pursue_for_frames(1)
	assert_true(crossed)
	assert_lt(enemy.position.distance_to(goal), 0.8)
	assert_eq(enemy.last_seen, goal)
	assert_false(enemy.aiming)


func test_long_detour_retry_observes_changes_outside_local_grid() -> void:
	var goal := remember_position_and_hide_player()
	box(Vector3(0, 1.5, 0), Vector3(2, 3, 18))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var nav = enemy.navigation
	nav.build_path(enemy, goal, player)
	assert_false(nav.path.is_empty())
	if nav.path.is_empty():
		return
	var side := 0.0
	for point in nav.path:
		if point.x == 0:
			side = signf(point.y)
	assert_ne(side, 0.0)
	box(Vector3(0, 1.5, side * 15), Vector3(2, 3, 12))
	await get_tree().physics_frame
	await get_tree().physics_frame
	nav.direction(enemy, goal, player)
	nav.direction(enemy, goal, player, 1.0)
	assert_false(nav.path.is_empty())
	for point in nav.path:
		if point.x == 0:
			assert_lt(point.y * side, -9.0, "retry uses the other end")
