extends "res://addons/gut/test.gd"
var world: Node3D
func before_each() -> void:
	world = load("res://scenes/main.tscn").instantiate()
	add_child(world)
func after_each() -> void:
	world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
func test_checkpoint_keys_and_deep_state_remain_compatible() -> void:
	for key in ["player_transform","car_transform","enemy_transform","enemy_state","driving","missions","economy","territories","logistics","police","enemy_visible","target_transform","health","magazine","reserve"]:
		assert_true(world.checkpoint.has(key),key)
	var original: Dictionary = world.checkpoint.duplicate(true)
	world.territories.claim("yards")
	assert_eq(original.territories.owners.yards,"rivals")
	world.restore_checkpoint(original)
	assert_eq(world.territories.owners.yards,"rivals")
	assert_eq(world.economy.cash,800)
	assert_eq(world.player.pistol.magazine,8)
func test_management_pause_freezes_all_existing_physics_controllers() -> void:
	assert_false(world.player.is_physics_processing())
	assert_true(world.begin_turn())
	assert_true(world.player.is_physics_processing())
	world.open_management()
	for controller in [world.player,world.car,world.enemy,world.missions,world.police]:
		assert_false(controller.is_physics_processing())
	world.close_management()
	assert_true(world.player.is_physics_processing())
func test_turn_settlement_is_once_and_accepted_failure_survives_restore() -> void:
	world.begin_turn()
	assert_true(world.missions.start("delivery"))
	world.missions.abandon()
	var saved: Dictionary = world.checkpoint.duplicate(true)
	assert_true(world.end_turn())
	var cash: int = world.economy.cash
	assert_false(world.end_turn())
	assert_eq(world.economy.cash,cash)
	world.restore_checkpoint(saved)
	assert_eq(world.missions.states.delivery,world.missions.State.FAILED)
	assert_eq(world.missions.results.size(),1)
