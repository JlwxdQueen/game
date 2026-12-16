extends SceneTree

const TerritoryScript = preload("res://scripts/territories.gd")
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


func defeat_and_claim() -> void:
	world.enemy.take_damage(100)
	world.player.position = world.missions.objective_position() + Vector3(2.4, 0.1, 0)
	await frames(3)
	action("interact")


func run_checks() -> void:
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	world.player.camera = null
	var territories: Node = world.territories
	check(territories.owners.home == TerritoryScript.PLAYER and territories.owners.yards == TerritoryScript.RIVALS, "start with own home and rival quarters")
	check(territories.can_capture("yards") and not territories.can_capture("docks") and not territories.can_capture("home"), "only neighboring rival quarter can be captured")
	action("territory_map")
	check(world.territory_map.visible and not world.management_ui.visible and not world.player.is_physics_processing(), "M opens map from planning and freezes world")
	action("map_docks")
	action("retry")
	check(territories.planned_id.is_empty() and world.territory_map.visible, "map rejects non-neighboring port")
	world.territory_map.buttons.home.pressed.emit()
	check(not world.confirm_map_selection(), "map rejects own quarter")
	action("capture_mission")
	action("retry")
	check(territories.planned_id == "yards" and world.management_ui.visible and not world.territory_map.visible, "keyboard selection plans capture and returns to planning")
	check(territories.owners.yards == TerritoryScript.RIVALS and world.economy.forecast().territory_income == 0, "planning alone gives no quarter or income")
	world.clear_capture_plan()
	check(territories.planned_id.is_empty(), "expansion plan can be removed")
	world.open_map()
	world.territory_map.buttons.yards.pressed.emit()
	world.territory_map.confirm_button.pressed.emit()
	check(territories.planned_id == "yards", "map buttons select and confirm capture")
	world.begin_turn()
	action("capture_mission")
	check(world.missions.active_id == "capture" and world.missions.capture_target_id == "yards", "planned capture launches during operations")
	world.open_map()
	check(not world.enemy.is_physics_processing(), "map also freezes an active encounter")
	check(not world.start_capture("docks"), "map cannot replace an active capture with another target")
	world.close_map()
	world.enemy.take_damage(100)
	check(territories.owners.yards == TerritoryScript.RIVALS, "defeating guard alone does not grant quarter")
	world.player.take_damage(100)
	action("retry")
	check(territories.owners.yards == TerritoryScript.RIVALS and not world.enemy.dead and world.missions.capture_target_id == "yards", "death before occupation restores rival ownership and guard")
	await defeat_and_claim()
	check(territories.owners.yards == TerritoryScript.PLAYER and territories.racket_income() == 60, "occupation transfers owner and adds passive income")
	check(territories.can_capture("docks") and not territories.can_capture("yards"), "captured neighbor unlocks port without allowing recapture")
	check(world.economy.forecast().net == 390 and world.economy.forecast().territory_income == 60, "forecast includes new recurring income and one-off capture bonus")
	action("interact")
	check(world.missions.results.size() == 1 and territories.racket_income() == 60, "repeated occupation cannot duplicate income")
	world.player.take_damage(100)
	action("retry")
	check(territories.owners.yards == TerritoryScript.PLAYER and world.enemy.dead, "accepted capture survives later death")
	world.end_turn()
	check(world.economy.cash == 1190 and world.economy.last_statement.territory_income == 60, "settlement pays captured-quarter income once")
	world.next_turn()
	check(territories.owners.yards == TerritoryScript.PLAYER and world.economy.forecast().territory_income == 60, "ownership and recurring income persist into next turn")
	check(world.enemy.position.distance_to(territories.position_of("docks")) < 0.2, "new guard belongs to remaining rival quarter")
	world.begin_turn()
	action("capture_mission")
	check(world.territory_map.visible, "without a plan key 2 opens target map")
	action("map_docks")
	action("retry")
	check(world.missions.capture_target_id == "docks" and world.missions.objective_position() == territories.position_of("docks"), "second quarter has a distinct mission location")
	action("abandon_mission")
	check(territories.owners.docks == TerritoryScript.RIVALS and territories.racket_income() == 60, "failed capture grants no new quarter or income")
	world.player.take_damage(100)
	action("retry")
	check(territories.owners.docks == TerritoryScript.RIVALS and world.missions.states.capture == world.missions.State.FAILED, "accepted failed capture stays failed after death")
	world.end_turn()
	world.next_turn()
	world.open_map()
	# On turn three the newly acquired yard is threatened. Concentrate guards
	# there while this regression exercises expansion rather than manual defense.
	world.adjust_guard("home", -2)
	world.adjust_guard("route", -1)
	world.adjust_guard("yards", 3)
	world.territory_map.select_district("docks")
	world.confirm_map_selection()
	world.begin_turn()
	action("capture_mission")
	await defeat_and_claim()
	check(territories.racket_income() == 160 and territories.first_capturable().is_empty(), "both captured quarters yield combined income and no enemy targets")
	world.end_turn()
	world.next_turn()
	check(not world.enemy.visible and world.enemy.dead, "owned quarters do not respawn rival guards")
	check(not world.start_capture("docks") and not world.start_capture("yards"), "fully owned map cannot generate duplicate capture")
	world.reset_positions()
	check(territories.racket_income() == 0 and territories.owners.yards == TerritoryScript.RIVALS and world.economy.cash == 800, "explicit full reset restores original ownership and economy")
	print("CHECKS COMPLETE; failures=", failures)
	world.queue_free()
	await process_frame
	quit(failures)
