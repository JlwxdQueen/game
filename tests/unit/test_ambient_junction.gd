extends "res://addons/gut/test.gd"

const Layout = preload("res://scripts/district_layout.gd")
const Streets = preload("res://scripts/ambient/street_routes.gd")
const Routes = preload("res://scripts/ambient/car_routes.gd")
const Step = preload("res://scripts/ambient/route_step.gd")
const Traffic = preload("res://scripts/ambient/junction_traffic.gd")
const Clearance = preload("res://scripts/ambient/car_clearance.gd")
const Host = preload("res://scripts/toolkit/build_host.gd")
const DT := 1.0 / 60

var east: Dictionary
var south: Dictionary
var west: Dictionary
var turn: Dictionary
var two: Dictionary
var key: String


func before_all() -> void:
	var graph: Dictionary = Streets.build(Layout.ROADS).graph
	var ids := {}
	for node in graph.nodes:
		ids[Vector2(node.at[0], node.at[2])] = node.id
	var horizontal := [ids[Vector2(-48, 36.5)], ids[Vector2(0, 36.5)], ids[Vector2(64, 36.5)]]
	var vertical := [ids[Vector2(3.5, -16)], ids[Vector2(3.5, 40)], ids[Vector2(3.5, 78)]]
	east = Routes.build(graph, horizontal)
	south = Routes.build(graph, vertical)
	west = Routes.build(graph, [ids[Vector2(64, 43.5)], ids[Vector2(0, 43.5)], ids[Vector2(-48, 43.5)]])
	turn = Routes.build(graph, [horizontal[0], horizontal[1], vertical[1], vertical[2]])
	two = Routes.build(graph, horizontal + [ids[Vector2(100, 36.5)]])
	key = east.junctions[0].junction


func _car(id: int, path: Dictionary, back := 0.0) -> Dictionary:
	var step := Step.new(path, 9.0)
	step.advance(20, path.junctions[0].enter - Traffic.HALF - back)
	return {"id": id, "path": path, "step": step}


# Separating axes of the two padded vehicle rectangles.
func _separate(a, b) -> bool:
	var x: Vector3 = a.tangent.cross(Vector3.UP)
	var y: Vector3 = b.tangent.cross(Vector3.UP)
	for axis: Vector3 in [x, y, a.tangent, b.tangent]:
		var radius := Traffic.HALF * (absf(axis.dot(a.tangent)) + absf(axis.dot(b.tangent)))
		radius += Clearance.BOX.x * 0.5 * (absf(axis.dot(x)) + absf(axis.dot(y)))
		if absf(axis.dot(a.position - b.position)) >= radius - 0.001:
			return true
	return false


func _safe(cars: Array, traffic) -> bool:
	for i in cars.size():
		var car: Dictionary = cars[i]
		var zone: Dictionary = car.path.junctions[0]
		var d: float = car.step.distance
		if d > zone.enter - Traffic.HALF + 0.001 and d < zone.exit + Traffic.HALF:
			if traffic.owner(key) != car.id:
				return false
		for j in i:
			if not _separate(car.step, cars[j].step):
				return false
	return true


func _drive_through(cars: Array) -> Array:
	var traffic := Traffic.new()
	var order := []
	var safe := true
	for tick in 900:
		traffic.advance(cars, DT)
		var id := traffic.owner(key)
		if id >= 0 and not order.has(id):
			order.append(id)
		safe = safe and _safe(cars, traffic)
		if cars.all(func(c): return c.step.position == c.path.points[-1]):
			break
	assert_true(safe)
	assert_true(cars.all(func(c): return c.step.position == c.path.points[-1]))
	assert_eq(traffic.owner(key), -1)
	return order


func test_simultaneous_straights_are_independent_of_input_order() -> void:
	assert_eq(_drive_through([_car(2, east), _car(1, south)]), [1, 2])
	assert_eq(_drive_through([_car(1, south), _car(2, east)]), [1, 2])


func test_turn_and_three_way_queue_preserve_arrival_before_id() -> void:
	assert_eq(_drive_through([_car(9, turn), _car(3, west)]), [3, 9])
	assert_eq(_drive_through([_car(1, south, 2.0), _car(8, east, 1.0), _car(9, west)]), [9, 8, 1])


func test_following_gap_on_shared_approach_and_removing_leader() -> void:
	var traffic := Traffic.new(1.5)
	var leader := _car(8, turn, 3.0)
	var follower := _car(1, east, 16.0)
	leader.step.speed = 0.0
	traffic.advance([follower, leader], 10.0)
	var expected := Clearance.BOX.z + traffic.gap
	assert_almost_eq(leader.step.position.distance_to(follower.step.position), expected, 0.001)
	var at: float = follower.step.distance
	traffic.advance([leader, follower], DT)
	assert_almost_eq(follower.step.distance, at, 0.001)
	traffic.advance([follower], DT)
	assert_gt(follower.step.distance, at)


func test_blocked_exit_allows_other_direction_then_reopens() -> void:
	var host := Host.new()
	add_child_autofree(host)
	var block := host.block("Barrier", Vector3.ONE, Vector3(11, 0.5, 36.5), Color.WHITE)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var clearance := Clearance.new()
	var allowed := clearance.clear_segment.bind(host.get_world_3d().direct_space_state)
	var traffic := Traffic.new()
	var a := _car(1, east)
	var b := _car(2, south)
	traffic.advance([a], DT, allowed)
	assert_eq(traffic.owner(key), -1)
	traffic.advance([a, b], DT, allowed)
	assert_eq(traffic.owner(key), 2)
	block.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var safe := true
	for tick in 220:
		traffic.advance([a, b], DT, allowed)
		safe = safe and _safe([a, b], traffic)
		if traffic.owner(key) == 1:
			break
	assert_true(safe)
	assert_eq(traffic.owner(key), 1)


func test_merging_exit_requires_space_for_tail_and_gap() -> void:
	var traffic := Traffic.new()
	var leader := _car(7, south)
	leader.step.advance(20, south.junctions[0].exit + 6.0 - leader.step.distance)
	leader.step.speed = 0.0
	var a := _car(2, turn)
	traffic.advance([leader, a], DT)
	assert_eq(traffic.owner(key), -1)
	leader.step.speed = 9.0
	traffic.advance([leader, a], 0.5)
	assert_eq(traffic.owner(key), -1)
	traffic.advance([a, leader], DT)
	assert_eq(traffic.owner(key), 2)


func test_owner_is_not_timed_out_and_removal_releases_waiter() -> void:
	var traffic := Traffic.new()
	var a := _car(1, east)
	var b := _car(2, south)
	traffic.advance([a, b], 1.0)
	a.step.speed = 0.0
	traffic.advance([b, a], 600.0)
	assert_eq(traffic.owner(key), 1)
	assert_almost_eq(b.step.distance, south.junctions[0].enter - Traffic.HALF, 0.001)
	traffic.advance([b], DT)
	assert_eq(traffic.owner(key), 2)
	traffic.reset()
	assert_eq(traffic.owner(key), -1)


func test_large_tick_cannot_skip_a_stop_or_take_two_junctions() -> void:
	var traffic := Traffic.new()
	var a := _car(1, two, 10.0)
	var b := _car(2, south, 10.0)
	traffic.advance([a, b], 100.0)
	assert_almost_eq(a.step.distance, two.junctions[0].enter - Traffic.HALF, 0.001)
	traffic.advance([b, a], 100.0)
	assert_eq(traffic.owner(key), 1)
	assert_almost_eq(b.step.distance, south.junctions[0].enter - Traffic.HALF, 0.001)
	assert_lt(a.step.distance, two.junctions[1].enter - Traffic.HALF)
	traffic.advance([a, b], 100.0)
	assert_eq(traffic.owner(key), 2)
	assert_almost_eq(a.step.distance, two.junctions[1].enter - Traffic.HALF, 0.001)


func test_follower_stays_clear_while_leader_turns_off_shared_lane() -> void:
	var traffic := Traffic.new()
	var a := _car(8, turn)
	var b := _car(1, east, 8.0)
	a.step.speed = 4.0
	var safe := true
	var closest := INF
	for tick in 750:
		traffic.advance([b, a], DT)
		safe = safe and _safe([a, b], traffic)
		if a.step.distance < turn.junctions[0].enter:
			closest = minf(closest, a.step.position.distance_to(b.step.position))
	assert_true(safe)
	assert_almost_eq(closest, Clearance.BOX.z + traffic.gap + 4.0 * DT, 0.001)
	assert_eq(a.step.position, turn.points[-1])
	assert_eq(b.step.position, east.points[-1])


func test_waiter_cannot_enter_while_only_the_tail_is_inside() -> void:
	var traffic := Traffic.new()
	var a := _car(1, east)
	var b := _car(2, south)
	var zone: Dictionary = east.junctions[0]
	var to_exit: float = zone.exit - a.step.distance
	traffic.advance([a, b], (to_exit + 1.0) / a.step.speed)
	assert_gt(a.step.distance, zone.exit)
	assert_lt(a.step.distance, zone.exit + Traffic.HALF)
	var stopped: float = b.step.distance
	traffic.advance([b, a], DT)
	assert_eq(traffic.owner(key), 1)
	assert_eq(b.step.distance, stopped)
	traffic.advance([a, b], 1.0)
	assert_gt(a.step.distance, zone.exit + Traffic.HALF)
	assert_eq(b.step.distance, stopped)
	traffic.advance([b, a], DT)
	assert_eq(traffic.owner(key), 2)
	assert_gt(b.step.distance, stopped)
