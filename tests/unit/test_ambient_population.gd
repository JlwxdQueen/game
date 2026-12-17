extends "res://addons/gut/test.gd"

const Population = preload("res://scripts/ambient/ambient_population.gd")
const Port = preload("res://scripts/ambient/port_population.gd")
const Walks = preload("res://scripts/ambient/walk_routes.gd")
const Host = preload("res://scripts/toolkit/build_host.gd")
const Lab = preload("res://scenes/tests/population_lab.tscn")

var host: Node3D
var camera: Camera3D
var population: Population


func _setup() -> void:
	host = Host.new()
	add_child_autofree(host)
	camera = Camera3D.new()
	host.add_child(camera)
	_look(Vector3.RIGHT * 200)
	population = Population.new()
	host.add_child(population)


func _look(at: Vector3) -> void:
	camera.position = at + Vector3(0, 10, 5)
	camera.look_at(at)


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _walks() -> Dictionary:
	return {"walk": [Walks.make_path(Vector3.ZERO, Vector3.RIGHT * 12),
		Walks.make_path(Vector3(5, 0, -4), Vector3(5, 0, 4))]}


func test_real_lab_two_laps_bounded_counts_and_repeatable_reset() -> void:
	var lab := Lab.instantiate()
	add_child_autofree(lab)
	await _ticks(35)
	var pop: Population = lab.population
	assert_eq(pop.errors, [])
	assert_eq(pop.agents.car.size(), 2)
	assert_eq(pop.agents.walk.size(), 2)
	if pop.agents.car.size() != 2 or pop.agents.walk.size() != 2:
		return
	var initial := [pop.agents.car[0].path.id, pop.agents.walk[0].path.id]
	var walkers := [pop.agents.walk[0].step.position, pop.agents.walk[1].step.position]
	var cars: Array = pop.agents.car.duplicate()
	var laps := [0, 0]
	var bounded := true
	var waited := false
	var smooth := true
	for tick in 4500:
		var old := [cars[0].step.distance, cars[1].step.distance]
		var at := [cars[0].step.position, cars[1].step.position]
		await get_tree().physics_frame
		bounded = bounded and pop.agents.car.size() == 2 and pop.agents.walk.size() == 2
		for i in 2:
			if cars[i].step.distance < old[i]:
				laps[i] += 1
			smooth = smooth and at[i].distance_to(cars[i].step.position) < 0.134
			waited = waited or cars[i].wait > 0.1
		if laps.min() >= 2:
			break
	assert_true(bounded)
	assert_true(smooth)
	assert_true(waited)
	assert_gte(laps.min(), 2)
	for i in 2:
		assert_ne(pop.agents.walk[i].step.position, walkers[i])
	pop.set_enabled(false)
	var stopped: float = cars[0].step.distance
	await _ticks(4)
	assert_eq(cars[0].step.distance, stopped)
	pop.reset()
	pop.reset()
	assert_false(cars[0].view.visible)
	await _ticks(3)
	assert_eq(pop.get_child_count(), 0)
	lab.focus = lab.Layout.DOCKS
	lab.update_view()
	pop.set_enabled(true)
	await _ticks(35)
	assert_eq([pop.agents.car[0].path.id, pop.agents.walk[0].path.id], initial)
	assert_eq(pop.get_child_count(), 4)


func test_empty_candidates_zero_limits_and_bad_data() -> void:
	_setup()
	population.configure({}, Port.profile(), {"camera": camera})
	population.set_enabled(true)
	await _ticks(5)
	assert_eq(population.get_child_count(), 0)
	population.configure({"walk": [{}]}, Port.profile(), {"camera": camera})
	await _ticks(3)
	assert_eq(population.errors.size(), 1)
	population.configure(_walks(), {}, {"camera": camera})
	population.set_enabled(true)
	assert_false(population.is_physics_processing())
	assert_eq(population.get_child_count(), 0)


func test_in_frame_and_protected_starts_then_reserve_crossing_walks() -> void:
	_setup()
	var protected := [Vector3.ZERO, Vector3(5, 0, -4)]
	population.configure(_walks(), Port.profile(), {"camera": camera, "protected": protected})
	population.set_enabled(true)
	await _ticks(40)
	assert_eq(population.agents.walk.size(), 0)
	_look(Vector3(3, 0, -2))
	protected.clear()
	await _ticks(40)
	assert_eq(population.agents.walk.size(), 0)
	_look(Vector3.RIGHT * 200)
	await _ticks(75)
	assert_eq(population.agents.walk.size(), 1)


func test_blocked_start_retries_and_stalled_walker_retires_only_offscreen() -> void:
	_setup()
	var actor: Node3D = host.block("Player", Vector3.ONE, Vector3.UP * 0.5, Color.WHITE)
	var profile := Port.profile()
	profile.timeout = 0.2
	var routes := _walks()
	routes.walk.resize(1)
	population.configure(routes, profile, {"camera": camera, "player": actor})
	population.set_enabled(true)
	await _ticks(20)
	assert_eq(population.agents.walk.size(), 0)
	actor.position.x = 20
	await _ticks(3)
	assert_eq(population.agents.walk.size(), 0)
	await _ticks(20)
	assert_eq(population.agents.walk.size(), 1)
	var walker: Dictionary = population.agents.walk[0]
	_look(Vector3.ZERO)
	actor.position.x = 2
	await _ticks(90)
	assert_lt(walker.step.position.x, 1.1)
	assert_gt(walker.wait, profile.timeout)
	assert_eq(population.agents.walk.size(), 1)
	_look(Vector3.RIGHT * 200)
	await _ticks(4)
	assert_true(population.agents.walk.is_empty())
	actor.position.x = 20
	await _ticks(22)
	assert_eq(population.agents.walk.size(), 1)
	assert_ne(population.agents.walk[0].id, walker.id)


func test_sedan_stops_for_mobile_bodies_and_resumes() -> void:
	_setup()
	var routes := Port.routes()
	routes.car.resize(1)
	var start: Vector3 = routes.car[0].points[0]
	var forward := start.direction_to(routes.car[0].points[1])
	var profile := Port.profile()
	profile.walk_limit = 0
	var patrol := preload("res://scripts/police.gd").new()
	var context := {"camera": camera, "player": preload("res://scripts/player.gd").new(),
		"car": preload("res://scripts/car.gd").new(), "patrol": patrol}
	# Keep the real collision shapes stationary without starting a World session.
	for key in ["player", "car", "patrol"]:
		host.add_child(context[key])
		context[key].set_physics_process(false)
		context[key].position = Vector3(150, 0, 0)
	var snapshot := patrol.snapshot()
	snapshot.state = patrol.State.PURSUIT
	patrol.restore(snapshot)
	assert_true(patrol.active())
	population.configure(routes, profile, context)
	population.set_enabled(true)
	await _ticks(4)
	assert_eq(population.agents.car.size(), 1)
	var car: Dictionary = population.agents.car[0]
	for key in ["player", "car", "patrol"]:
		var here: Vector3 = car.step.position
		context[key].position = here + forward * 3.8
		await _ticks(15)
		assert_gt(car.wait, 0.05)
		assert_lt(car.step.position.distance_to(here), 1.2)
		context[key].position = Vector3(150, 1, 0)
		await _ticks(5)
		assert_eq(car.wait, 0.0)


func test_circuit_seam_cannot_skip_first_crossing() -> void:
	var path: Dictionary = Port.routes().car[0]
	var traffic := preload("res://scripts/ambient/junction_traffic.gd").new()
	var step := preload("res://scripts/ambient/route_step.gd").new(path, 8.0)
	step.advance(100, path.length - 2)
	traffic.advance([{"id": 0, "path": path, "step": step}], 100.0)
	assert_almost_eq(step.distance, path.junctions[0].enter - traffic.HALF, 0.001)
