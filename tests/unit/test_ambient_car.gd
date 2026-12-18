extends "res://addons/gut/test.gd"

const Layout = preload("res://scripts/district_layout.gd")
const District = preload("res://scripts/district_builder.gd")
const Host = preload("res://scripts/toolkit/build_host.gd")
const Streets = preload("res://scripts/ambient/street_routes.gd")
const Routes = preload("res://scripts/ambient/car_routes.gd")
const Clearance = preload("res://scripts/ambient/car_clearance.gd")
const Step = preload("res://scripts/ambient/route_step.gd")
const View = preload("res://scripts/ambient/sedan_view.gd")
const Parked = preload("res://scenes/props/parked_vehicle.tscn")

var graph: Dictionary
var ids := {}
var turn: Array


func before_all() -> void:
	graph = Streets.build(Layout.ROADS).graph
	for node in graph.nodes:
		ids[Vector2(node.at[0], node.at[2])] = node.id
	turn = [ids[Vector2(-48, 36.5)], ids[Vector2(0, 36.5)], ids[Vector2(3.5, 40)], ids[Vector2(3.5, 78)]]


func test_only_forward_chains_with_complete_turns_are_accepted() -> void:
	var reverse := turn.duplicate()
	reverse.reverse()
	assert_eq(Routes.build(graph, reverse), {})
	assert_eq(Routes.build(graph, turn.slice(0, 3)), {})
	assert_eq(Routes.build(graph, turn.slice(1)), {})
	assert_eq(Routes.build(graph, [turn[0], turn[-1]]), {})
	assert_eq(Routes.build(graph, []), {})
	var straight := Routes.build(graph, [turn[0], turn[1], ids[Vector2(64, 36.5)]])
	var zone: Dictionary = straight.junctions[0]
	assert_eq(zone.exit - zone.enter, 14.0)
	var path := Routes.build(graph, turn)
	assert_eq(path.junctions.size(), 1)
	var bend: Dictionary = path.junctions[0]
	assert_eq(bend.junction, zone.junction)
	assert_eq(bend.enter, 31.0)
	assert_almost_eq(bend.exit - bend.enter, PI * 10.5 / 2, 0.01)
	var tight := Routes.build(graph, [turn[0], turn[1], ids[Vector2(-3.5, 40)], ids[Vector2(-3.5, -16)]])
	var short_zone: Dictionary = tight.junctions[0]
	assert_almost_eq(short_zone.exit - short_zone.enter, PI * 3.5 / 2, 0.01)


func _bounds(root: Node3D) -> AABB:
	var bounds := AABB()
	for child in root.get_children():
		if child is MeshInstance3D:
			bounds = bounds.merge(child.transform * child.get_aabb())
	return bounds


func test_moving_sedan_keeps_visual_dimensions_without_static_groups_or_body() -> void:
	var view := View.new()
	add_child_autofree(view)
	await get_tree().process_frame
	assert_eq(view.get_child_count(), 1)
	assert_true(view.get_child(0).mesh is ArrayMesh)
	assert_false(view.is_class("CollisionObject3D"))
	assert_eq(view.find_children("*", "CollisionObject3D", true, false).size(), 0)
	assert_false(view.is_processing_input())
	var sizes := [Vector3(1.8, 1.55, 4.3), Vector3(1.8, 1.55, 3.6),
		Vector3(1.8, 1.55, 4.5), Vector3(1.88, 2.15, 4.7)]
	for model in 4:
		var parked := Parked.instantiate()
		parked.model = model
		add_child_autofree(parked)
		assert_eq(parked.get_meta("vehicle_model"), model)
		assert_eq(parked.get_child(0).shape.size, sizes[model])
		for group in ["police_obstacle", "street_decoration_root", "parked_vehicle"]:
			assert_true(parked.is_in_group(group))
			assert_false(view.is_in_group(group))
		if model == 0:
			assert_eq(_bounds(view), _bounds(parked))
			assert_almost_eq(_bounds(view).size.x, Clearance.SIZE.x, 0.001)
			assert_almost_eq(_bounds(view).size.z, Clearance.SIZE.z, 0.001)


func test_blocked_arc_exit_and_new_obstacle_on_straight() -> void:
	var arena := Host.new()
	add_child_autofree(arena)
	var path := Routes.build(graph, turn)
	var clearance := Clearance.new()
	var obstacle := arena.block("Barrier", Vector3(0.1, 2, 0.1), path.points[17] + Vector3.UP, Color.WHITE)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := arena.get_world_3d().direct_space_state
	assert_false(clearance.accepts(path, Layout.ROADS, space))
	obstacle.position = path.points[-2] + Vector3(1.07, 1, 4)
	await get_tree().physics_frame
	assert_false(clearance.accepts(path, Layout.ROADS, space))
	obstacle.position = Vector3(80, 1, 80)
	await get_tree().physics_frame
	assert_true(clearance.accepts(path, Layout.ROADS, space))
	assert_false(clearance.accepts(path, [Layout.ROADS[7]], space))
	var car := Step.new(path, 10.0)
	var allowed := clearance.clear_segment.bind(space)
	obstacle.position = car.position + Vector3(8, 1, 0)
	await get_tree().physics_frame
	assert_eq(car.advance(1.5, INF, allowed), 0.0)
	assert_eq(car.advance(0.5, INF, allowed), 5.0)
	assert_eq(car.advance(0.1, INF, allowed), 0.0)
	obstacle.position = car.position + Vector3.UP
	await get_tree().physics_frame
	assert_eq(car.advance(1.0, INF, allowed), 0.0)
	obstacle.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_eq(car.advance(0.1, INF, allowed), 1.0)


func test_port_drive_follows_tangent_and_stops_after_turn() -> void:
	var arena := Host.new()
	add_child_autofree(arena)
	District.new().build(arena)
	var view := View.new()
	arena.add_child(view)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var path := Routes.build(graph, turn)
	var clearance := Clearance.new()
	var space := arena.get_world_3d().direct_space_state
	assert_true(clearance.accepts(path, Layout.ROADS, space))
	var car := Step.new(path, 9.0)
	var allowed := clearance.clear_segment.bind(space)
	view.pose(car.position, car.tangent)
	assert_eq(-view.basis.z, Vector3.RIGHT)
	var smooth := true
	var on_road := true
	for tick in 600:
		await get_tree().physics_frame
		var last := view.position
		var nose := -view.basis.z
		var moved := car.advance(1.0 / 60, INF, allowed)
		view.pose(car.position, car.tangent)
		if moved == 0:
			break
		smooth = smooth and last.distance_to(view.position) <= 0.1501
		smooth = smooth and nose.angle_to(-view.basis.z) < 0.06 and nose.dot(view.position - last) > 0
		for x in [-1, 1]:
			for z in [-1, 1]:
				var corner := view.transform * (Clearance.SIZE * Vector3(x, 0, z) / 2)
				var flat := Vector2(corner.x, corner.z)
				on_road = on_road and Layout.ROADS.any(func(road): return road.has_point(flat))
	assert_true(smooth)
	assert_true(on_road)
	assert_eq(view.position, Vector3(3.5, 0.06, 68))
	assert_eq(-view.basis.z, Vector3.BACK)
	assert_eq(car.advance(5.0), 0.0)
