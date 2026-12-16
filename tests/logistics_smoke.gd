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


func advance_to_turn_two() -> void:
	world.reset_positions()
	world.begin_turn()
	world.missions.start("delivery")
	world.missions.abandon()
	world.end_turn()
	world.next_turn()


func run_checks() -> void:
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	world.player.camera = null
	var supply: Node = world.logistics
	check(supply.crew == 4 and supply.reserve() == 0 and supply.guards.route == 2, "initial crew is distributed without exceeding total")
	check(world.economy.forecast().transport_cost == 40 and world.economy.forecast().net == 150, "safe supply route appears separately in unchanged base forecast")
	action("logistics")
	check(world.logistics_ui.visible and not world.player.is_physics_processing(), "L opens paused logistics screen")
	check(not world.adjust_guard("route", 1) and not world.adjust_guard("yards", 1), "cannot overassign crew or guard rival land")
	check(world.choose_supply_route("short") and supply.route_is_hostile() and world.economy.forecast().net == 170, "short rival route is cheaper but hostile")
	check(world.hire_guard() and supply.crew == 5 and supply.reserve() == 1 and world.economy.cash == 700, "hiring costs money and adds a reserve fighter")
	check(world.adjust_guard("route", 1) and supply.guards.route == 3 and supply.reserve() == 0, "reserve can reinforce route")
	world.close_logistics()
	world.begin_turn()
	check(supply.event.status == "auto" and not supply.is_pending(), "adequate guards defeat weak attack without mission")
	check(not world.choose_supply_route("safe") and not world.hire_guard() and not world.adjust_guard("home", -1), "routes and guard assignments are locked during operations")
	world.missions.start("delivery")
	world.missions.abandon()
	world.end_turn()
	world.next_turn()
	check(supply.preview_attack().strength == 4 and supply.preview_attack().target == "route", "rival shortcut causes a stronger warned attack")
	check(world.hire_guard() and world.adjust_guard("route", 1), "reinforcements can meet the warned threat")
	world.begin_turn()
	check(supply.event.status == "auto" and supply.guards.route == 4, "sufficient hired guards also handle stronger attack automatically")
	advance_to_turn_two()
	world.choose_supply_route("short")
	world.begin_turn()
	check(supply.is_pending() and world.missions.active_id.is_empty(), "insufficient guards create queued defense without interrupting free roam")
	check(not world.end_turn(), "cannot skip unresolved attack at end of turn")
	action("map_docks")
	check(world.missions.active_id == "defense", "key 3 launches defense mission")
	world.player.position = supply.defense_position() + Vector3(0, 0.1, 5)
	await frames(3)
	for i in 4:
		var facing: Vector3 = world.enemy.position
		facing.y = world.player.position.y
		world.player.look_at(facing)
		world.player.pistol.try_fire()
		await frames(16)
	check(world.enemy.dead and supply.is_pending(), "actual pistol fight wins defense but requires confirmation")
	world.player.position = supply.defense_position() + Vector3(0, 0.1, 2)
	action("interact")
	check(supply.event.status == "saved" and not supply.supply_lost and world.economy.forecast().revenue == 300, "confirmed defense preserves supply and business revenue")
	world.player.take_damage(100)
	action("retry")
	check(supply.event.status == "saved" and world.missions.states.defense == world.missions.State.SUCCESS, "accepted successful defense survives death")
	advance_to_turn_two()
	world.choose_supply_route("short")
	world.begin_turn()
	world.start_defense()
	world.player.take_damage(100)
	action("retry")
	check(supply.is_pending() and not supply.supply_lost and world.missions.active_id == "defense" and not world.enemy.dead, "death during defense restores active fight rather than accepting loss")
	world.missions.abandon()
	check(supply.supply_lost and supply.convoy_loss == 100 and world.economy.forecast().revenue == 0, "failed route defense loses cargo and stops current-turn revenue")
	world.player.take_damage(100)
	action("retry")
	check(supply.event.status == "lost" and supply.supply_lost and supply.convoy_loss == 100, "accepted cargo loss survives later death")
	world.end_turn()
	check(world.economy.cash == 640 and not world.end_turn(), "cargo loss and expenses settle once")
	world.next_turn()
	check(not supply.supply_lost and supply.convoy_loss == 0 and world.economy.forecast().revenue == 300, "next turn purchases a new shipment without restoring lost previous cargo")
	world.reset_positions()
	world.upgrade_business()
	world.adjust_guard("home", -2)
	world.begin_turn()
	world.start_defense()
	world.missions.abandon()
	check(not supply.business_active and world.economy.forecast().revenue == 0 and world.economy.forecast().business_cost == 0, "undefended home raid closes business instead of taking last home quarter")
	check(world.economy.business_level == 1, "destroyed business loses previously purchased upgrades")
	world.player.take_damage(100)
	action("retry")
	check(not supply.business_active and world.territories.owners.home == world.territories.PLAYER, "business loss persists while player retains base")
	world.end_turn()
	world.next_turn()
	check(not supply.business_active and not world.upgrade_business(), "business stays closed next turn and cannot be upgraded")
	check(world.reopen_business() and world.economy.cash == 100 and supply.business_active, "paid recovery opens a new base-level business and supplier link")
	check(not world.reopen_business() and world.economy.cash == 100, "repeated recovery cannot charge twice")
	world.reset_positions()
	world.begin_turn()
	world.start_capture("yards")
	world.enemy.take_damage(100)
	world.player.position = world.missions.objective_position() + Vector3(2.4, 0.1, 0)
	action("interact")
	world.end_turn()
	world.next_turn()
	world.begin_turn()
	world.missions.start("delivery")
	world.missions.abandon()
	world.end_turn()
	world.next_turn()
	var protected_branch: Dictionary = world.checkpoint.duplicate(true)
	check(supply.preview_attack().target == "yards" and supply.preview_attack().strength == 3, "new quarter receives visible predictable threat")
	world.adjust_guard("home", -1)
	world.adjust_guard("yards", 1)
	world.begin_turn()
	world.start_defense()
	world.missions.abandon()
	check(world.territories.owners.yards == world.territories.RIVALS and world.territories.racket_income() == 0, "failed quarter defense transfers territory and removes its income")
	check(supply.guards.yards == 0 and supply.reserve() == 1, "guards from lost quarter return to abstract reserve")
	world.player.take_damage(100)
	action("retry")
	check(world.territories.owners.yards == world.territories.RIVALS and world.territories.can_capture("yards"), "lost quarter stays lost after death and can be recaptured later")
	world.restore_checkpoint(protected_branch)
	world.adjust_guard("home", -2)
	world.adjust_guard("route", -1)
	world.adjust_guard("yards", 3)
	world.begin_turn()
	check(supply.event.status == "auto" and not supply.is_pending() and world.territories.owners.yards == world.territories.PLAYER, "moving guards to warned quarter prevents loss without player mission")
	world.reset_positions()
	check(supply.crew == 4 and supply.guards.home == 2 and supply.route_id == "safe" and supply.business_active, "full reset restores logistics and guard assignments")
	print("CHECKS COMPLETE; failures=", failures)
	world.queue_free()
	await process_frame
	quit(failures)
