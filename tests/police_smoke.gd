extends SceneTree

const Positions = preload("res://tests/test_positions.gd")

const PoliceScript = preload("res://scripts/police.gd")
var world: Node3D
var failures := 0
var escapes := 0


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


func reset_operations() -> void:
	world.reset_positions()
	world.begin_turn()
	world.player.camera = null


func check_street_reports() -> void:
	reset_operations()
	var patrol: CharacterBody3D = world.police
	var gun: Node3D = world.player.pistol
	await frames(5)
	check(gun.try_fire() and not patrol.active(), "practice at spawn stays available")
	await frames(16)
	world.player.position = Positions.CLEAR_PLAYER
	check(world.missions.start("delivery"), "delivery starts before mission shot")
	check(gun.try_fire() and not patrol.active(), "mission shots do not start a pursuit")
	world.missions.abandon()
	check(not gun.try_fire() and not patrol.active(), "rejected request cannot trigger a report")
	await frames(16)
	world.player.position = Positions.CLEAR_PLAYER
	check(gun.try_fire() and patrol.active(), "street shot starts pursuit without P")
	var spent: int = gun.magazine
	check(world.checkpoint.magazine == spent and world.checkpoint.police.state == PoliceScript.State.IDLE, "checkpoint includes spent round but no patrol")
	await frames(16)
	patrol.position = Positions.WALL_FRONT
	world.player.position = Positions.WALL_BACK
	check(patrol.state == PoliceScript.State.PURSUIT and gun.try_fire() and patrol.last_seen == world.player.position, "report survives the frame before contact loss")
	await frames(16)
	world.player.position.x += 2
	check(patrol.state == PoliceScript.State.SEARCHING, "patrol loses sight behind block")
	patrol.unseen_seconds = 4.9
	var parked: Vector3 = patrol.position
	var report: Vector3 = world.player.position
	check(gun.try_fire() and patrol.last_seen == report and patrol.unseen_seconds == 0.0, "another shot updates search location and timer")
	check(patrol.position == parked and patrol.state == PoliceScript.State.SEARCHING and patrol.repath_remaining == 0.0, "report redirects same patrol without visual contact")
	world.player.position.x += 3
	await frames(12)
	check(patrol.active() and patrol.last_seen == report, "search continues at report without tracking hidden movement")
	world.player.take_damage(100)
	action("retry")
	check(not patrol.active() and gun.magazine == spent and world.missions.results.size() == 1, "retry preserves first report checkpoint and accepted operation")
	var previous: Dictionary = world.checkpoint
	world.player.position = Vector3(500, 0, 500)
	check(gun.try_fire() and not patrol.active() and world.checkpoint == previous, "failed dispatch leaves checkpoint intact")


func run_checks() -> void:
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	world.police.escaped.connect(func() -> void: escapes += 1)
	var police: CharacterBody3D = world.police
	check(not police.active() and not police.visible and not world.start_chase(), "patrol stays absent and cannot start in planning")
	world.begin_turn()
	world.player.camera = null
	await frames(5)
	world.missions.start("delivery")
	check(not world.start_chase(), "test pursuit cannot interrupt active mission")
	world.missions.abandon()
	action("police_test")
	check(police.active() and police.visible and police.collision_layer == 1, "P spawns one active patrol")
	var origin: Vector3 = police.position
	var distance: float = police.position.distance_to(world.player.position)
	check(distance >= 11 and distance <= 21, "patrol spawns nearby rather than on player")
	check(not world.start_chase() and police.position == origin, "repeated P cannot cancel or respawn pursuit")
	check(not world.missions.start("capture", "yards") and not world.end_turn(), "pursuit blocks new operation and settlement")
	await frames(75)
	check(police.position.distance_to(world.player.position) < distance - 2, "patrol actually drives toward foot target")
	world.open_management()
	var frozen_position: Vector3 = police.position
	var frozen_arrest: float = police.arrest_seconds
	await frames(60)
	check(police.position == frozen_position and police.arrest_seconds == frozen_arrest, "business window freezes patrol and arrest timer")
	world.close_management()
	await frames(600)
	check(world.arrested and police.state == PoliceScript.State.ARRESTED and world.death_panel.visible, "stationary foot target can be arrested")
	check(world.player.health == 100 and not police.is_physics_processing(), "arrest freezes world without killing player")
	action("retry")
	check(not world.arrested and not police.active() and not police.visible, "retry restores pre-pursuit checkpoint")
	check(world.missions.states.delivery == world.missions.State.FAILED and world.missions.results.size() == 1 and world.economy.cash == 800, "arrest retry retains already accepted mission result and money")
	reset_operations()
	world.player.set_driving(true)
	world.car.occupied = true
	await frames(3)
	world.start_chase()
	check(police.target_actor() == world.car, "patrol targets occupied car")
	var car_start: Vector3 = world.car.position
	var cop_start: Vector3 = police.position
	Input.action_press("move_forward")
	var segment := 0
	for i in 1000:
		await physics_frame
		if i == 60:
			check(world.car.position.distance_to(car_start) > 3 and police.position.distance_to(cop_start) > 2, "both cars move during real driving pursuit")
		if segment == 0 and world.car.position.z < -46:
			Input.action_press("move_left")
			segment = 1
		elif segment == 1 and world.car.rotation.y > PI / 2 - 0.05:
			Input.action_release("move_left")
			segment = 2
		elif segment == 2 and world.car.position.x < -78:
			Input.action_press("move_left")
			segment = 3
		elif segment == 3 and world.car.rotation.y > PI - 0.05:
			Input.action_release("move_left")
			segment = 4
		if not police.active() or world.arrested:
			break
	Input.action_release("move_forward")
	Input.action_release("move_left")
	check(not police.active() and not world.arrested and escapes == 1, "actual acceleration and turns lose patrol without teleporting")
	check(not police.visible and police.collision_layer == 0, "escape removes patrol collider and lights")
	check(world.missions.start("delivery"), "operations become available again after escape")
	reset_operations()
	world.start_chase()
	police.position = Positions.WALL_FRONT
	world.player.position = Positions.WALL_BACK
	police.last_seen = Positions.WALL_LAST_SEEN
	var last_seen: Vector3 = police.last_seen
	await frames(5)
	check(police.state == PoliceScript.State.SEARCHING and police.last_seen == last_seen, "building hides player and patrol preserves last known position")
	action("pause_game")
	var elapsed: float = police.unseen_seconds
	await frames(80)
	check(police.unseen_seconds == elapsed, "pause freezes search countdown")
	action("pause_game")
	police.position = Positions.CLEAR_PLAYER
	world.player.position = Positions.CLEAR_ENEMY
	await frames(4)
	check(police.state == PoliceScript.State.PURSUIT and police.unseen_seconds == 0, "visible player resets search countdown")
	police.position = Positions.WALL_FRONT
	world.player.position = Positions.WALL_BACK
	police.last_seen = Positions.WALL_LAST_SEEN
	await frames(330)
	check(not police.active() and escapes == 2, "five seconds without sight ends search")
	reset_operations()
	world.start_chase()
	world.player.position = Positions.Layout.CAR_SPAWN + Vector3(3, 0, 0)
	action("interact")
	check(world.car.occupied and police.active() and police.target_actor() == world.car, "entering car does not clear wanted level")
	await frames(600)
	check(world.arrested, "stationary driver can also be arrested")
	action("retry")
	check(not world.arrested and not police.active(), "driver arrest also restores checkpoint")
	world.start_chase()
	world.player.take_damage(100)
	action("retry")
	check(not world.player.dead and not police.active(), "death during pursuit restores pre-pursuit state")
	world.start_chase()
	world.reset_positions()
	check(not police.active() and police.collision_layer == 0 and world.economy.cash == 800, "full reset clears wanted level and patrol")
	await check_street_reports()
	print("CHECKS COMPLETE; failures=", failures)
	world.queue_free()
	await process_frame
	quit(failures)
