extends SceneTree

const Positions = preload("res://tests/test_positions.gd")

var world: Node3D
var failures := 0


func _initialize() -> void:
	call_deferred("run_checks")


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func check(condition: bool, message: String) -> void:
	print(("PASS: " if condition else "FAIL: ") + message)
	if not condition:
		failures += 1


func action(name: String) -> void:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = true
	world._unhandled_input(event)


func arrange(player_at: Vector3, enemy_at: Vector3) -> void:
	world.reset_positions()
	world.begin_turn()
	world.player.camera = null
	world.player.position = player_at
	world.enemy.position = enemy_at


func run_checks() -> void:
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	world.begin_turn()
	await frames(5)
	check(world.player.health == 100 and not world.enemy.alerted, "safe starting position")
	arrange(Positions.CLEAR_PLAYER, Positions.FAR_ENEMY)
	await frames(3)
	check(world.enemy.alerted, "enemy detects nearby visible player")
	var distance: float = world.enemy.position.distance_to(world.player.position)
	await frames(25)
	check(world.enemy.position.distance_to(world.player.position) < distance - 0.5, "enemy approaches firing distance")
	arrange(Positions.WALL_FRONT, Positions.WALL_BACK)
	world.enemy.alerted = true
	await frames(3)
	check(not world.enemy.has_line_of_sight(), "building blocks line of sight")
	var hidden_position: Vector3 = world.enemy.position
	await frames(100)
	check(world.player.health == 100 and not world.enemy.aiming, "enemy does not aim or damage through building")
	check(world.enemy.position.distance_to(hidden_position) < 0.2, "enemy does not walk blindly through building")
	world.enemy.locked_aim = world.player.position + Vector3.UP * 1.05
	world.enemy.fire()
	check(world.player.health == 100, "enemy bullet ray also stops at wall")
	arrange(Positions.CLEAR_PLAYER, Positions.CLEAR_ENEMY)
	await frames(3)
	check(world.enemy.aiming and world.player.health == 100, "enemy telegraphs shot before damage")
	var aim_remaining: float = world.enemy.aim_remaining
	action("pause_game")
	await frames(70)
	check(world.enemy.aim_remaining == aim_remaining and world.player.health == 100, "pause freezes enemy aiming")
	action("pause_game")
	await frames(44)
	check(world.player.health == 80, "stationary player takes one 20-damage hit")
	arrange(Positions.CLEAR_PLAYER, Positions.CLEAR_ENEMY)
	await frames(3)
	# Move through the real controller: teleporting would invalidate the physics
	# broadphase for a tick and intentionally cause a fresh aim after sight returns.
	Input.action_press("move_back")
	await frames(44)
	Input.action_release("move_back")
	check(world.player.health == 100, "moving after aim lock dodges the shot")
	arrange(Positions.CLEAR_PLAYER, Positions.CLEAR_ENEMY)
	await frames(3)
	world.enemy.set_physics_process(false)
	world.player.look_at(Vector3(Positions.CLEAR_ENEMY.x, world.player.position.y, Positions.CLEAR_ENEMY.z))
	for i in 4:
		world.player.pistol.try_fire()
		await frames(16)
	check(world.enemy.dead and world.enemy.health == 0 and world.enemy.collision_layer == 0, "player can defeat enemy in four shots")
	var player_health: int = world.player.health
	await frames(90)
	check(world.player.health == player_health, "defeated enemy causes no further damage")
	arrange(Positions.CLEAR_PLAYER, Positions.CLEAR_ENEMY)
	await frames(450)
	check(world.player.dead and world.player.health == 0 and world.death_panel.visible, "five enemy hits kill player and show retry screen")
	check(not world.player.pistol.try_fire() and not world.player.pistol.try_reload(), "dead player cannot shoot or reload")
	check(not world.enemy.is_physics_processing() and not world.car.is_physics_processing(), "death freezes encounter")
	action("retry")
	check(not world.player.dead and world.player.health == 100, "retry restores player health")
	check(not world.enemy.dead and world.enemy.health == 100 and not world.enemy.alerted, "retry restores enemy state")
	check(world.player.pistol.magazine == 8 and world.player.pistol.reserve == 24, "retry restores checkpoint ammunition")
	check(world.player.global_transform == world.checkpoint.player_transform and world.enemy.global_transform == world.checkpoint.enemy_transform, "retry restores checkpoint positions")
	check(not world.death_panel.visible and world.enemy.is_physics_processing(), "retry resumes simulation")
	arrange(Positions.CLEAR_PLAYER, Positions.CLEAR_ENEMY)
	world.player.set_driving(true)
	world.car.occupied = true
	await frames(120)
	check(world.player.health == 100 and not world.enemy.aiming, "enemy does not shoot invisible driver")
	print("CHECKS COMPLETE; failures=", failures)
	world.queue_free()
	await process_frame
	quit(failures)
