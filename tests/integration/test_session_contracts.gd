extends "res://addons/gut/test.gd"
const World = preload("res://scripts/world.gd")
const MAIN = preload("res://scenes/main.tscn")
const POPULATED = preload("res://scenes/tests/population_session_lab.tscn")
var world: World


func _start_session(scene: PackedScene = MAIN) -> void:
	world = scene.instantiate()
	add_child(world)
func after_each() -> void:
	await _unload_session()


func _unload_session() -> void:
	world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
func test_checkpoint_keys_and_deep_state_remain_compatible() -> void:
	_start_session()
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
	_start_session()
	assert_false(world.player.is_physics_processing())
	assert_true(world.begin_turn())
	assert_true(world.player.is_physics_processing())
	world.open_management()
	for controller in [world.player,world.car,world.enemy,world.missions,world.police]:
		assert_false(controller.is_physics_processing())
	world.close_management()
	assert_true(world.player.is_physics_processing())
func test_turn_settlement_is_once_and_accepted_failure_survives_restore() -> void:
	_start_session()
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


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	world._unhandled_input(event)


func _population_state() -> Array:
	var pop := world.population
	var state := [pop._cooldown, pop._next_id, pop._rng.state, pop._cursor.duplicate(),
		pop._traffic._tick, pop._traffic._owners.duplicate(), pop._traffic._arrival.duplicate()]
	for kind in pop.agents:
		for agent in pop.agents[kind]:
			state.append([agent.id, agent.view.get_instance_id(), agent.view.transform,
				agent.step.distance, agent.step.direction, agent.wait])
			if kind == "walk":
				state.append(agent.view.get_node("LeftFoot").position)
	return state


func _assert_frozen() -> void:
	assert_false(world.population.is_physics_processing())
	var before := _population_state()
	await _ticks(8)
	assert_eq_deep(_population_state(), before)


func _assert_populated() -> void:
	var pop := world.population
	assert_true(pop.is_physics_processing())
	assert_eq(pop.errors, [])
	assert_eq(pop.get_child_count(), 4)
	assert_eq(pop.agents.car.size(), 2)
	assert_eq(pop.agents.walk.size(), 2)


func _wait_for_queue() -> void:
	var pop := world.population
	for tick in 300:
		await get_tree().physics_frame
		if not pop._traffic._owners.is_empty() and pop.agents.car.any(func(c): return c.wait > 0):
			break
	_assert_populated()
	assert_false(pop._traffic._owners.is_empty())
	assert_false(pop._traffic._arrival.is_empty())


func test_population_freezes_with_all_windows_and_resumes_existing_views() -> void:
	_start_session(POPULATED)
	var pop := world.population
	await _assert_frozen()
	assert_eq(pop.get_child_count(), 0)
	assert_true(world.begin_turn())
	await _wait_for_queue()
	for key in [KEY_ESCAPE, KEY_B, KEY_M, KEY_L]:
		var before := _population_state()
		_key(key)
		await _assert_frozen()
		_key(key)
		assert_eq_deep(_population_state(), before)
		assert_true(pop.is_physics_processing())
	var car: Dictionary = pop.agents.car[0]
	var walker: Dictionary = pop.agents.walk[0]
	var car_at: Vector3 = car.step.position
	var walker_at: Vector3 = walker.step.position
	await _ticks(2)
	assert_gt(car.step.position.distance_to(car_at), 0.0)
	assert_lt(car.step.position.distance_to(car_at), 0.28)
	assert_ne(walker.step.position, walker_at)


func test_default_checkpoint_repeated_restore_and_backspace() -> void:
	_start_session()
	assert_true(world.begin_turn())
	await _ticks(20)
	assert_false(world.population.is_physics_processing())
	assert_eq(world.population._routes, {})
	assert_eq(world.population.get_child_count(), 0)
	assert_true(world.missions.start("delivery"))
	world.missions.abandon()
	var legacy: Dictionary = world.checkpoint.duplicate(true)
	await _unload_session()
	_start_session(POPULATED)
	assert_eq(world.checkpoint.keys(), legacy.keys())
	assert_eq(legacy.size(), 15)
	world.restore_checkpoint(legacy)
	await _wait_for_queue()
	var pop := world.population
	var count := pop.find_children("*", "", true, false).size()
	for i in 10:
		var old := pop.get_children()
		world.restore_checkpoint(legacy)
		assert_true(pop._traffic._owners.is_empty())
		assert_true(pop._traffic._arrival.is_empty())
		assert_true(old.all(func(view): return not view.visible))
		await _ticks(40)
		assert_true(old.all(func(view): return not is_instance_valid(view)))
		_assert_populated()
		assert_eq(pop.find_children("*", "", true, false).size(), count)
		assert_eq(world.missions.states.delivery, world.missions.State.FAILED)
		assert_eq(world.missions.results.size(), 1)
		assert_eq(world.economy.cash, legacy.economy.cash)
	var last := pop.get_children()
	_key(KEY_BACKSPACE)
	await _assert_frozen()
	assert_true(last.all(func(view): return not is_instance_valid(view)))
	assert_eq(pop.get_child_count(), 0)
	assert_eq(world.missions.results.size(), 0)


func test_death_and_real_arrest_freeze_population_until_retry() -> void:
	_start_session(POPULATED)
	assert_true(world.begin_turn())
	await _ticks(40)
	_assert_populated()
	var before := _population_state()
	assert_true(world.missions.start("delivery"))
	world.missions.abandon()
	assert_eq_deep(_population_state(), before)
	var cash: int = world.economy.cash
	for reason in ["death", "arrest"]:
		var old := world.population.get_children()
		if reason == "death":
			world.player.take_damage(100)
			assert_true(world.player.dead)
		else:
			assert_true(world.start_chase())
			for tick in 600:
				await get_tree().physics_frame
				if world.arrested:
					break
			assert_true(world.arrested)
		await _assert_frozen()
		_key(KEY_ENTER)
		await _ticks(40)
		_assert_populated()
		assert_true(old.all(func(view): return not is_instance_valid(view)))
		assert_eq(world.missions.results.size(), 1)
		assert_eq(world.missions.states.delivery, world.missions.State.FAILED)
		assert_eq(world.economy.cash, cash)


func test_results_keep_population_until_new_turn_without_duplicate_payment() -> void:
	_start_session(POPULATED)
	assert_true(world.begin_turn())
	await _ticks(40)
	_assert_populated()
	var pop := world.population
	var old := pop.get_children()
	assert_true(world.missions.start("delivery"))
	world.missions.abandon()
	var saved := _population_state()
	var expected: int = world.economy.forecast().closing_cash
	assert_true(world.end_turn())
	assert_eq_deep(_population_state(), saved)
	await _assert_frozen()
	assert_false(world.end_turn())
	assert_eq(world.economy.cash, expected)
	assert_eq(world.economy.ledger.size(), 1)
	assert_true(world.next_turn())
	await _assert_frozen()
	assert_true(old.all(func(view): return not is_instance_valid(view)))
	assert_eq(pop.get_child_count(), 0)
	assert_eq(world.economy.cash, expected)
	assert_eq(world.economy.ledger.size(), 1)
	assert_true(world.begin_turn())
	await _ticks(40)
	_assert_populated()
