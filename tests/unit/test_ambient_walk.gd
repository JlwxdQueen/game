extends "res://addons/gut/test.gd"

const Layout = preload("res://scripts/district_layout.gd")
const District = preload("res://scripts/district_builder.gd")
const Host = preload("res://scripts/toolkit/build_host.gd")
const Routes = preload("res://scripts/ambient/walk_routes.gd")
const Clearance = preload("res://scripts/ambient/walk_clearance.gd")
const Step = preload("res://scripts/ambient/route_step.gd")
const View = preload("res://scripts/ambient/walker_view.gd")
const Bounds := Rect2(-20, -20, 40, 40)


func test_crossing_cuts_both_sides_and_keeps_curb_clearance() -> void:
	var paths := Routes.build([Rect2(-25, -7, 50, 14), Rect2(-7, -25, 14, 50)], Bounds, Rect2())
	assert_eq(paths.size(), 8)
	var spans := []
	for path in paths:
		var a: Vector3 = path.points[0]
		var b: Vector3 = path.points[1]
		if a.z == b.z:
			spans.append(Vector3(a.x, b.x, a.z))
	for side in [-8.5, 8.5]:
		assert_has(spans, Vector3(-19.55, -8, side))
		assert_has(spans, Vector3(8, 19.55, side))


func test_water_and_narrow_remnants() -> void:
	var roads := [Rect2(-7, -20, 14, 40)]
	var paths := Routes.build(roads, Bounds, Rect2(-20, -20, 40, 10))
	assert_eq(paths.size(), 2)
	for path in paths:
		assert_almost_eq(path.points[0].z, -9.55, 0.001)
	assert_eq(Routes.build(roads, Bounds, Rect2(-20, -20, 40, 38)), [])


func test_step_carries_remainder_across_corner_and_reversal() -> void:
	var path := {"points": [Vector3.ZERO, Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT + Vector3.BACK]}
	var walk := Step.new(path, 3.0, true)
	assert_eq(walk.advance(1.0, 2.5), 2.5)
	assert_eq(walk.position, Vector3(1, 0, 0.5))
	assert_eq(walk.tangent, Vector3.FORWARD)
	assert_eq(walk.advance(1.0), 3.0)
	assert_eq(walk.position, Vector3(1, 0, 0.5))
	assert_eq(walk.tangent, Vector3.BACK)
	var one_way := Step.new(path, 3.0)
	assert_eq(one_way.advance(1.0), 2.0)
	assert_eq(one_way.advance(1.0), 0.0)
	assert_eq(Step.new({}, 3.0, true).advance(1.0), 0.0)
	path.loop = true
	var loop := Step.new(path, 4.0)
	loop.advance(1.0)
	assert_almost_eq(loop.position.x, 2.0 - sqrt(2.0), 0.001)


func test_capsule_splits_path_and_waits_for_obstacle_removal() -> void:
	var arena := Host.new()
	add_child_autofree(arena)
	var barrier := arena.block("Barrier", Vector3(0.1, 2, 1), Vector3.UP, Color.WHITE)
	var path := Routes.make_path(Vector3.LEFT * 5, Vector3.RIGHT * 5)
	var clearance := Clearance.new()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := arena.get_world_3d().direct_space_state
	var allowed := clearance.clear_segment.bind(space)
	assert_false(allowed.call(Vector3.ZERO, Vector3.RIGHT * 3))
	var free := clearance.free_paths([path], space)
	assert_eq(free.size(), 2)
	for part in free:
		assert_true(allowed.call(part.points[0], part.points[1]))
	var walk := Step.new(path, 2.0, true)
	walk.advance(2, INF, allowed)
	assert_eq(walk.position, Vector3.LEFT)
	assert_eq(walk.advance(1, INF, allowed), 0.0)
	barrier.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_eq(walk.advance(1, INF, allowed), 2.0)
	assert_eq(walk.position, Vector3.RIGHT)


func test_port_walk_out_and_back_on_prepared_street() -> void:
	var arena := Host.new()
	add_child_autofree(arena)
	District.new().build(arena)
	var view := View.new()
	arena.add_child(view)
	assert_eq(view.find_children("*", "CollisionObject3D", true, false).size(), 0)
	assert_false(view.is_processing_input())
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := arena.get_world_3d().direct_space_state
	var clearance := Clearance.new()
	var candidates := Routes.build(Layout.ROADS, Layout.BOUNDS, Layout.WATER)
	var paths := clearance.free_paths(candidates, space)
	assert_gt(paths.size(), 0)
	if paths.is_empty():
		return
	var path: Dictionary = paths[0]
	for candidate in paths:
		var meters: float = candidate.points[0].distance_to(candidate.points[1])
		if meters >= 8.0 and meters <= 15.0:
			path = candidate
			break
	gut.p("Port walk " + path.id)
	var walk := Step.new(path, 1.5, true)
	var length: float = path.points[0].distance_to(path.points[1])
	var allowed := clearance.clear_segment.bind(space)
	var start := walk.position
	view.pose(start, walk.tangent, 0)
	var farthest := 0.0
	var turned := false
	var returned := false
	var safe := true
	var smooth := true
	for tick in range(ceili(2 * length * 60 / walk.speed) + 2):
		await get_tree().physics_frame
		var last := view.position
		var moved := walk.advance(1.0 / 60, INF, allowed)
		view.pose(walk.position, walk.tangent, moved)
		smooth = smooth and moved > 0 and last.distance_to(view.position) <= 0.0251
		farthest = maxf(farthest, view.position.distance_to(start))
		var point := Vector2(view.position.x, view.position.z)
		for road: Rect2 in Layout.ROADS:
			safe = safe and not road.grow(Routes.RADIUS).has_point(point)
		safe = safe and not Layout.WATER.grow(Routes.RADIUS).has_point(point)
		if walk.direction < 0:
			turned = true
		elif turned:
			returned = true
			break
	assert_true(safe)
	assert_true(smooth)
	assert_true(returned)
	assert_almost_eq(farthest, length, 0.026)
	assert_lt(view.position.distance_to(start), 0.026)
	assert_true((-view.basis.z).is_equal_approx(walk.tangent))


func test_gait_alternates_and_freezes_when_blocked() -> void:
	var view := View.new()
	add_child_autofree(view)
	var left := view.get_node("LeftFoot") as Node3D
	var right := view.get_node("RightFoot") as Node3D
	view.pose(Vector3.ZERO, Vector3.FORWARD, View.STRIDE / 4)
	assert_gt(left.position.y, right.position.y)
	var before := left.position
	view.pose(Vector3.ZERO, Vector3.FORWARD, 0)
	assert_eq(left.position, before)
	view.pose(Vector3.ZERO, Vector3.FORWARD, View.STRIDE / 2)
	assert_lt(left.position.y, right.position.y)
