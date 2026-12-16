extends SceneTree

const Positions = preload("res://tests/test_positions.gd")

const EconomyScript = preload("res://scripts/economy.gd")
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


func run_checks() -> void:
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	world.player.camera = null
	var economy: Node = world.economy
	check(economy.phase == EconomyScript.Phase.PLANNING and world.management_ui.visible, "game starts in planning")
	check(economy.cash == 800 and economy.forecast().net == 150, "starting cash and base forecast")
	check(not world.missions.start("delivery") and not world.player.is_physics_processing(), "planning blocks missions and world simulation")
	check(world.upgrade_business() and economy.cash == 400 and economy.business_level == 2, "upgrade charges cash immediately")
	check(economy.forecast().net == 270 and economy.investment_this_turn == 400, "upgrade changes revenue and operating cost in forecast")
	check(not world.upgrade_business() and economy.cash == 400, "cannot spend unavailable money")
	check(world.begin_turn() and not world.management_ui.visible, "begin operations closes planning")
	check(not world.upgrade_business(), "business investment is locked during operations")
	check(not world.end_turn() and economy.cash == 400 and economy.ledger.is_empty(), "cannot skip every operation or receive premature income")
	world.player.pistol.try_fire()
	world.player.pistol.try_reload()
	var reload_time: float = world.player.pistol.reload_remaining
	world.open_management()
	var position_before: Vector3 = world.player.position
	Input.action_press("move_forward")
	await frames(25)
	Input.action_release("move_forward")
	check(world.player.position == position_before and world.player.pistol.reload_remaining == reload_time, "business window freezes movement and reload")
	world.close_management()
	await frames(80)
	action("delivery_mission")
	check(not world.end_turn(), "cannot end turn with an active mission")
	world.car.position = MissionScript.PICKUP + Vector3(0, 0.1, 0)
	world.car.occupied = true
	world.player.set_driving(true)
	await frames(3)
	action("interact")
	world.car.position = MissionScript.DESTINATION + Vector3(0, 0.1, 0)
	world.car.velocity = Vector3.ZERO
	await frames(3)
	action("interact")
	check(economy.cash == 400 and economy.forecast().mission_bonus == 120, "mission bonus remains pending until settlement")
	check(economy.forecast().net == 390, "forecast combines normal income and delivery bonus")
	await frames(20)
	check(economy.cash == 400, "free roaming does not auto-credit income")
	check(world.end_turn() and economy.cash == 790 and economy.ledger.size() == 1, "turn one settles exactly forecasted cash")
	check(economy.last_statement.opening_cash == 800 and economy.last_statement.investments == 400, "statement separates already-paid investment from turn expenses")
	check(not world.end_turn() and economy.cash == 790, "double settlement cannot duplicate income")
	check(economy.forecast().closing_cash == 790, "settled forecast reports actual closing cash instead of adding income again")
	world.player.set_driving(false)
	world.car.occupied = false
	world.player.take_damage(100)
	action("retry")
	check(economy.cash == 790 and economy.ledger.size() == 1 and economy.phase == EconomyScript.Phase.RESULTS, "checkpoint cannot undo or duplicate settled money")
	check(world.next_turn() and economy.turn == 2 and economy.cash == 790 and economy.business_level == 2, "next planning retains money and business improvement")
	check(world.missions.results.is_empty() and economy.investment_this_turn == 0, "new turn resets operations and investment total")
	check(not world.upgrade_business(), "next upgrade requires saving enough money")
	world.begin_turn()
	check(world.player.health == 100 and world.player.pistol.magazine == 8 and world.player.pistol.reserve == 24, "new turn provides health and finite combat ammo")
	action("delivery_mission")
	world.player.position = MissionScript.PICKUP + Vector3(0, 0.1, 5)
	world.player.look_at(MissionScript.PICKUP + Vector3.UP * 0.1)
	await frames(3)
	world.player.pistol.try_fire()
	await frames(16)
	world.player.pistol.try_fire()
	check(world.missions.states.delivery == MissionScript.State.FAILED, "destroying cargo gives real mission failure")
	check(not world.police.active(), "shot ending delivery remains a mission shot")
	check(economy.forecast().revenue == 460 and economy.forecast().mission_losses == 80 and economy.forecast().net == 190, "cargo loss adds expense without removing ordinary business income")
	world.end_turn()
	check(economy.cash == 980 and economy.ledger.size() == 2, "failed operation still permits correct turn settlement")
	world.next_turn()
	check(world.upgrade_business() and economy.cash == 180 and economy.business_level == 3, "saved profits fund the next improvement")
	check(not world.upgrade_business() and economy.cash == 180, "maximum level cannot charge an extra upgrade")
	world.begin_turn()
	action("capture_mission")
	world.enemy.take_damage(100)
	world.player.position = MissionScript.CAPTURE_POINT + Vector3(2.4, 0.1, 0)
	action("interact")
	check(economy.forecast().net == 630 and economy.forecast().mission_bonus == 180 and economy.forecast().territory_income == 60, "capture bonus and new territory income use same end-of-turn calculation")
	world.end_turn()
	check(economy.cash == 810 and economy.ledger.size() == 3 and economy.turn == 3, "three turns complete without restarting")
	check(economy.ledger.size() == 3 and economy.ledger[0].closing_cash == economy.ledger[1].opening_cash and economy.ledger[1].closing_cash == economy.ledger[2].opening_cash, "ledger balances carry between turns")
	world.reset_positions()
	check(economy.turn == 1 and economy.cash == 800 and economy.business_level == 1 and economy.ledger.is_empty(), "explicit full reset clears economy and returns to planning")
	print("CHECKS COMPLETE; failures=", failures)
	world.queue_free()
	await process_frame
	quit(failures)
