extends SceneTree

const Positions = preload("res://tests/test_positions.gd")

const Driver = preload("res://tests/drive_helpers.gd")
const MissionScript = preload("res://scripts/missions.gd")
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
	if name == "capture_mission":
		world.start_capture("yards")
		return
	var event := InputEventAction.new()
	event.action = name
	event.pressed = true
	world._unhandled_input(event)


func load_cargo() -> void:
	world.car.position = MissionScript.PICKUP + Vector3(0, 0.1, 0)
	world.car.rotation = Vector3.ZERO
	world.car.velocity = Vector3.ZERO
	world.car.occupied = true
	world.player.set_driving(true)
	await frames(3)
	action("interact")


func run_checks() -> void:
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	world.begin_turn()
	await frames(5)
	world.player.camera = null
	var missions: Node = world.missions
	check(missions.active_id.is_empty() and missions.results.is_empty(), "free roam starts with two available operations")
	action("delivery_mission")
	check(missions.active_id == "delivery" and missions.stage == "pickup", "keyboard starts delivery and creates cargo")
	check(not missions.start("capture"), "only one operation can be active")
	world.player.position = MissionScript.PICKUP
	check(not missions.interact() and missions.stage == "pickup", "cannot collect delivery without car")
	await load_cargo()
	check(missions.stage == "deliver" and missions.cargo.get_parent() == world.car, "E loads cargo without exiting car")
	check(missions.results.is_empty(), "loading is not yet a completed delivery")
	check(await Driver.drive(world, [Vector3(MissionScript.PICKUP.x, 0, MissionScript.DESTINATION.z), MissionScript.DESTINATION]), "drive between port and home through district streets")
	check(missions.near_objective(), "real driving and braking reaches destination")
	action("interact")
	check(missions.states.delivery == MissionScript.State.SUCCESS and missions.successful_count() == 1, "unloading completes delivery once")
	check(missions.active_id.is_empty() and world.car.occupied, "delivery returns to free roam in car")
	action("interact")
	action("interact")
	check(missions.results.size() == 1 and not missions.start("delivery"), "repeated E and restarting cannot duplicate success")
	world.player.set_driving(false)
	world.car.occupied = false
	world.player.take_damage(100)
	action("retry")
	check(missions.states.delivery == MissionScript.State.SUCCESS and missions.results.size() == 1, "death does not undo accepted delivery")
	action("capture_mission")
	check(missions.active_id == "capture" and not world.enemy.dead, "capture starts with a live guard")
	world.player.set_driving(false)
	world.car.occupied = false
	world.player.position = MissionScript.CAPTURE_POINT + Vector3(2.4, 0.1, 0)
	await frames(3)
	action("interact")
	check(missions.states.capture == MissionScript.State.ACTIVE, "cannot occupy guarded point")
	world.enemy.take_damage(100)
	check(missions.states.capture == MissionScript.State.ACTIVE, "defeating guard still requires occupation")
	world.player.take_damage(100)
	action("retry")
	check(missions.active_id == "capture" and not world.enemy.dead and missions.states.delivery == MissionScript.State.SUCCESS, "retry restarts capture guard while retaining earlier delivery success")
	world.player.set_driving(false)
	world.car.occupied = false
	world.player.position = MissionScript.CAPTURE_POINT + Vector3(2.4, 0.1, 0)
	await frames(3)
	world.enemy.take_damage(100)
	action("interact")
	check(missions.states.capture == MissionScript.State.SUCCESS and missions.successful_count() == 2, "E in cleared zone completes capture")
	action("interact")
	check(missions.results.size() == 2, "occupied zone does not duplicate result")
	world.player.take_damage(100)
	action("retry")
	check(world.enemy.dead and missions.successful_count() == 2, "completed capture and defeated guard survive later death")
	world.reset_positions()
	world.begin_turn()
	check(missions.results.is_empty() and missions.states.delivery == MissionScript.State.AVAILABLE, "explicit test reset clears operation results")
	action("delivery_mission")
	await load_cargo()
	world.player.set_driving(false)
	world.car.occupied = false
	world.player.position = MissionScript.PICKUP + Vector3(0, 0.1, 6)
	world.player.look_at(MissionScript.PICKUP + Vector3.UP * 0.1)
	await frames(3)
	world.player.pistol.try_fire()
	await frames(16)
	world.player.pistol.try_fire()
	check(missions.states.delivery == MissionScript.State.FAILED and missions.results.size() == 1, "actual bullets destroy carried cargo and fail delivery")
	check(not is_instance_valid(missions.cargo) and missions.active_id.is_empty(), "failed delivery removes cargo and returns free roam")
	world.player.take_damage(100)
	action("retry")
	check(missions.states.delivery == MissionScript.State.FAILED and not is_instance_valid(missions.cargo), "accepted cargo loss survives later death")
	world.reset_positions()
	world.begin_turn()
	action("delivery_mission")
	await load_cargo()
	world.player.set_driving(false)
	world.car.occupied = false
	world.player.take_damage(100)
	action("retry")
	check(missions.active_id == "delivery" and missions.stage == "pickup" and missions.cargo.health == 50, "death during active mission restores its starting stage and cargo")
	check(missions.results.is_empty() and world.player.pistol.magazine == 8, "death retry is not recorded as permanent mission failure")
	action("abandon_mission")
	check(missions.states.delivery == MissionScript.State.FAILED and missions.results.size() == 1, "X records explicit abandonment")
	check(not missions.abandon() and missions.results.size() == 1, "repeated abandonment cannot duplicate results")
	print("CHECKS COMPLETE; failures=", failures)
	world.queue_free()
	await process_frame
	quit(failures)
