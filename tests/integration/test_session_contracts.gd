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
	for key in [KEY_ESCAPE, KEY_B, KEY_M, KEY_L, KEY_K]:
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
	world.camera_follow.set_mode(2)
	world.camera_follow.yaw = 1.0
	world.camera_follow.lead = Vector2(1, 2)
	assert_true(world.next_turn())
	assert_eq(world.camera_follow.mode, 2)
	assert_eq(world.camera_follow.yaw, 0.0)
	assert_eq(world.camera_follow.lead, Vector2.ZERO)
	await _assert_frozen()
	assert_true(old.all(func(view): return not is_instance_valid(view)))
	assert_eq(pop.get_child_count(), 0)
	assert_eq(world.economy.cash, expected)
	assert_eq(world.economy.ledger.size(), 1)
	assert_true(world.begin_turn())
	await _ticks(40)
	_assert_populated()


func test_district_transfer_preserves_mission_priority_and_driving_checkpoint() -> void:
	_start_session()
	assert_true(world.begin_turn())
	assert_true(world.missions.start("delivery"))
	world.player.global_position = world.car.global_position + Vector3(2.1, 0.15, 0)
	await _ticks(2)
	_key(KEY_E)
	assert_true(world.car.occupied)
	assert_true(world.player.driving)
	world.car.global_position = world.missions.objective_position() + Vector3(0, 0.1, 0)
	world.car.velocity = Vector3.ZERO
	_key(KEY_E)
	assert_eq(world.missions.stage, "deliver", "E loads cargo before attempting exit")
	assert_true(world.car.occupied)
	world.capture_checkpoint()
	var checkpoint: Dictionary = world.checkpoint.duplicate(true)
	assert_true(checkpoint.driving)
	world.restore_checkpoint(checkpoint)
	assert_true(world.car.occupied)
	assert_true(world.player.driving)
	assert_false(world.player.visible)
	assert_eq(world.car.velocity, Vector3.ZERO)
	assert_eq(world.player.velocity, Vector3.ZERO)
	assert_eq(world.camera_position, world.car.global_position)
	assert_eq(world.missions.stage, "deliver")

func test_camera_settings_modal_freezes_and_preserves_checkpoint() -> void:
	_start_session()
	assert_true(world.begin_turn())
	var original: Dictionary = world.checkpoint.duplicate(true)
	var camera_id := world.camera.get_instance_id()
	assert_eq(world.camera_follow.mode, 2)
	assert_true(world.camera_follow.lead_enabled)
	for i in 3:
		_key(KEY_C)
	assert_eq(world.camera_follow.mode, 2)
	_key(KEY_H)
	assert_false(world.camera_follow.lead_enabled)
	_key(KEY_H)
	assert_true(world.camera_follow.lead_enabled)
	_key(KEY_K)
	assert_true(world.camera_settings.active)
	assert_false(world.player.is_physics_processing())
	var frozen := world.camera.global_transform
	_key(KEY_E)
	var shot := InputEventMouseButton.new()
	shot.button_index = MOUSE_BUTTON_LEFT
	shot.pressed = true
	world._unhandled_input(shot)
	await _ticks(5)
	assert_false(world.car.occupied)
	assert_false(world.player.pistol.shot_requested)
	assert_eq(world.camera.global_transform, frozen)
	assert_eq(world.player.pistol.magazine, 8)
	world.camera_settings._number_changed(0.6, "lead_seconds")
	_key(KEY_ESCAPE)
	assert_false(world.camera_settings.active)
	assert_true(world.player.is_physics_processing())
	assert_eq(world.camera_follow.lead_seconds, 0.6)
	world.restore_checkpoint(original)
	assert_eq(world.camera.get_instance_id(), camera_id)
	assert_eq(world.camera_follow.mode, 2)
	assert_true(world.camera_follow.lead_enabled)
	assert_eq(world.camera_follow.lead, Vector2.ZERO)
	assert_eq(world.camera_follow.yaw, 0.0)
	assert_eq(world.checkpoint.keys(), original.keys())


func test_camera_rotated_world_aim_and_real_shots_keep_minimap_north_fixed() -> void:
	_start_session()
	assert_true(world.begin_turn())
	world.camera_follow.set_mode(2)
	var map_point: Vector2 = world.minimap.project_world(world.player.global_position + Vector3(10, 0, 0))
	for heading in [PI / 2.0, PI, -PI / 2.0]:
		world.camera_follow.reset(world.player.global_position, heading, true)
		world._place_camera()
		var origin: Vector3 = world.player.global_position + Vector3.UP * world.player.pistol.SHOT_HEIGHT
		var point := origin + Vector3(0, 0, -4)
		var mouse := world.camera.unproject_position(point)
		world.player._aim_at_screen_position(mouse)
		assert_almost_eq(-world.player.global_basis.z, Vector3.FORWARD, Vector3.ONE * 0.001)
		assert_eq(world.minimap.project_world(world.player.global_position + Vector3(10, 0, 0)), map_point)
		world.player.pistol.reset_ammo()
		var endpoints: Array[Vector3] = []
		var listener := func(_muzzle: Vector3, endpoint: Vector3, _hit: bool) -> void: endpoints.append(endpoint)
		world.player.pistol.fired.connect(listener)
		assert_true(world.player.pistol.try_fire())
		world.player.pistol.fired.disconnect(listener)
		assert_eq(endpoints.size(), 1)
		if not endpoints.is_empty():
			assert_almost_eq(endpoints[0].x, origin.x, 0.001)
			assert_lt(endpoints[0].z, origin.z)
		assert_eq(world.player.pistol.magazine, 7)

func test_world_driving_camera_transition_and_restore() -> void:
	_start_session()
	assert_true(world.begin_turn())
	world.camera_follow.set_mode(2)
	world.camera_follow.lead_enabled = true
	world.car.global_position = Vector3(-48, 0.1, 40)
	world.car.rotation.y = PI / 2.0
	world.player.global_position = world.car.global_position + Vector3(0, 0.1, 3.2)
	await _ticks(3)
	_key(KEY_E)
	assert_true(world.car.occupied)
	Input.action_press("move_forward")
	await _ticks(70)
	Input.action_release("move_forward")
	assert_gt(absf(world.camera_follow.yaw), 0.6)
	assert_gt(world.camera_follow.lead.length(), 0.5)
	var before := world.camera_follow.yaw
	_key(KEY_E)
	assert_true(world.car.occupied, "moving too fast to exit")
	world.car.velocity = Vector3.ZERO
	_key(KEY_E)
	assert_false(world.car.occupied)
	assert_eq(world.camera_follow.yaw, before)
	await _ticks(360)
	assert_lt(absf(world.camera_follow.yaw), 0.01)
	assert_eq(world.camera_follow.lead, Vector2.ZERO)
	# Reset in driving state deterministically uses the restored chassis heading.
	var data: Dictionary = world.checkpoint.duplicate(true)
	data.driving = true
	data.car_transform = world.car.global_transform
	world.restore_checkpoint(data)
	assert_eq(world.camera_follow.mode, 2)
	assert_almost_eq(world.camera_follow.yaw, world.car.global_rotation.y, 0.001)
	assert_eq(world.camera_follow.lead, Vector2.ZERO)
	assert_eq(world.camera_position, world.car.global_position)


func test_rotating_fades_all_blocking_facades_and_restore_unfades() -> void:
	_start_session()
	var old: Dictionary = world.checkpoint.duplicate(true)
	# Isolated test obstacles outside the playable district, no new game content.
	var base := Vector3(300, 0, 300)
	world.player.global_position = base
	world.camera_follow.set_mode(2)
	world._reset_camera()
	var actor := base + Vector3.UP
	var offset := world.camera.global_position - actor
	var first := world.block("FadeTest1", Vector3.ONE * 2.0, actor + offset * 0.33, Color.WHITE)
	var second := world.block("FadeTest2", Vector3.ONE * 2.0, actor + offset * 0.66, Color.WHITE)
	var third := world.block("FadeTest3", Vector3.ONE * 2.0, actor + offset.rotated(Vector3.UP, PI / 2.0) * 0.5, Color.WHITE)
	for body in [first, second, third]:
		body.add_to_group("camera_obstacle")
	await _ticks(3)
	world.update_camera(0.0)
	assert_eq(first.get_meta("camera_fade"), 0.85)
	assert_eq(second.get_meta("camera_fade"), 0.85)
	assert_eq(third.get_meta("camera_fade"), 0.0)
	world.camera_follow.reset(base, PI / 2.0, true)
	world.update_camera(0.0)
	assert_eq(first.get_meta("camera_fade"), 0.0)
	assert_eq(second.get_meta("camera_fade"), 0.0)
	assert_eq(third.get_meta("camera_fade"), 0.85)
	world.restore_checkpoint(old)
	for body in [first, second, third]:
		assert_eq(body.get_meta("camera_fade"), 0.0)
		assert_eq(body.get_child(0).transparency, 0.0)

func test_centered_walk_in_district_keeps_controls_aim_and_drive_settings() -> void:
	_start_session()
	assert_true(world.begin_turn())
	_key(KEY_K)
	assert_eq(world.camera_follow.mode, 2)
	assert_true(world.camera_follow.lead_enabled)
	assert_eq(world.camera_follow.lead_seconds, 0.8)
	assert_eq(world.camera_follow.lead_max, 8.0)
	for key in world.camera_settings.controls:
		assert_false(key.begins_with("foot_"))
	_key(KEY_ESCAPE)
	var original: Dictionary = world.checkpoint.duplicate(true)
	world.player.global_position = Vector3(-48, 0.1, 40)
	world.player.velocity = Vector3.ZERO
	world._reset_camera()
	await _ticks(3)
	var start: Vector3 = world.player.global_position
	Input.action_press("move_right")
	await _ticks(240)
	Input.action_release("move_right")
	var movement: Vector3 = world.player.global_position - start
	assert_gt(movement.x, 15.0)
	assert_lt(absf(movement.z), 0.2)
	assert_eq(world.camera_follow.yaw, 0.0)
	# Test exact mouse ray and real shot with the centered view.
	world.player.global_position = world.target.global_position + Vector3(0, 0.1, 4)
	world.player.velocity = Vector3.ZERO
	world.camera_position = world.player.global_position
	world.update_camera(0.0)
	assert_true(world.in_practice_area())
	for key in [KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_F]:
		_key(key)
	await _ticks(25)
	assert_eq(world.camera_follow.yaw, 0.0)
	assert_eq(world.camera_follow.lead, Vector2.ZERO)
	var origin: Vector3 = world.player.global_position + Vector3.UP * world.player.pistol.SHOT_HEIGHT
	var point := origin + Vector3(0, 0, -4)
	var mouse := world.camera.unproject_position(point)
	world.player._aim_at_screen_position(mouse)
	assert_almost_eq(-world.player.global_basis.z, Vector3.FORWARD, Vector3.ONE * 0.001)
	var endpoints: Array[Vector3] = []
	var listener := func(_muzzle: Vector3, endpoint: Vector3, _hit: bool) -> void: endpoints.append(endpoint)
	world.player.pistol.fired.connect(listener)
	assert_true(world.player.pistol.try_fire())
	world.player.pistol.fired.disconnect(listener)
	assert_eq(endpoints.size(), 1)
	if not endpoints.is_empty():
		assert_almost_eq(endpoints[0].x, origin.x, 0.001)
		assert_lt(endpoints[0].z, origin.z)
	_key(KEY_ESCAPE)
	var frozen := world.camera.global_transform
	await _ticks(10)
	assert_eq(world.camera.global_transform, frozen)
	_key(KEY_ESCAPE)
	_key(KEY_F)
	await _ticks(360)
	assert_lt(absf(world.camera_follow.yaw), 0.01)
	world.restore_checkpoint(original)
	assert_eq(world.camera_follow.mode, 2)
	assert_eq(world.camera_follow.lead_seconds, 0.8)
	assert_eq(world.camera_follow.lead_max, 8.0)
	assert_eq(world.camera_follow.lead, Vector2.ZERO)
	assert_eq(world.checkpoint.keys(), original.keys())
