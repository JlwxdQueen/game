extends "res://addons/gut/test.gd"

const Layout = preload("res://scripts/district_layout.gd")
const Streets = preload("res://scripts/ambient/street_routes.gd")
const Traffic = preload("res://scripts/toolkit/traffic_builder.gd")


func test_port_lanes_follow_both_axes_and_connect_at_twenty_centers() -> void:
	var result := Streets.build(Layout.ROADS)
	assert_eq(result.errors, [])
	var graph: Dictionary = result.graph
	assert_eq(graph.lanes.size(), 18)
	var positions := {}
	var junctions := {}
	for node in graph.nodes:
		junctions[node.id] = node.junction
		positions[node.id] = Vector2(node.at[0], node.at[2])
	var centers := {}
	var links := {}
	for edge in graph.edges:
		links[[edge.from, edge.to]] = true
		if edge.kind == "junction":
			var a: Vector2 = positions[edge.from]
			var b: Vector2 = positions[edge.to]
			assert_eq((a - b).abs(), Vector2(3.5, 3.5))
			assert_eq(junctions[edge.from], junctions[edge.to])
			centers[junctions[edge.from]] = true
	assert_eq(centers.size(), 20)
	for x in [-96, -48, 0, 64, 100]:
		for z in [-66, -16, 40, 78]:
			assert_has(centers, Traffic.key(Vector2(x, z)))
	var directions := {}
	for lane in graph.lanes:
		var direction := Vector2(lane.direction[0], lane.direction[1])
		directions[direction] = directions.get(direction, 0) + 1
		assert_eq(lane.width, 7.0)
		for i in range(1, lane.nodes.size()):
			var a: String = lane.nodes[i - 1]
			var b: String = lane.nodes[i]
			assert_eq((positions[b] - positions[a]).normalized(), direction)
			assert_has(links, [a, b])
			assert_false(links.has([b, a]))
	assert_eq(directions, {Vector2.LEFT: 4, Vector2.RIGHT: 4, Vector2.UP: 5, Vector2.DOWN: 5})


func test_directed_loop_around_one_port_block() -> void:
	var graph: Dictionary = Streets.build(Layout.ROADS).graph
	var ids := {}
	for node in graph.nodes:
		ids[Vector2(node.at[0], node.at[2])] = node.id
	# Alternate four lane edges and four turns around the block by HOME.
	var loop := [
		Vector2(-48, 36.5), Vector2(0, 36.5),
		Vector2(3.5, 40), Vector2(3.5, 78),
		Vector2(0, 81.5), Vector2(-48, 81.5),
		Vector2(-51.5, 78), Vector2(-51.5, 40),
	]
	for i in loop.size():
		var a: String = ids.get(loop[i - 1], "")
		var b: String = ids.get(loop[i], "")
		assert_eq(Traffic.route_path(graph, a, b), [a, b])


func test_permutation_preserves_ids_and_edges_without_mutating_input() -> void:
	var roads := Layout.ROADS.duplicate()
	roads.reverse()
	var original := roads.duplicate()
	var graph: Dictionary = Streets.build(roads).graph
	assert_eq(roads, original)
	var expected: Dictionary = Streets.build(Layout.ROADS).graph
	assert_eq_deep(graph, expected)


func test_bad_rectangles_are_excluded_and_toolkit_errors_propagate() -> void:
	var valid := Rect2(-20, 1, 40, 8)
	var result := Streets.build([
		null, Rect2(0, 0, 0, 20), Rect2(0, 0, 8, 8), Rect2(0, 0, -8, 20),
		Rect2(0, 0, 2, 20), valid, valid,
	])
	assert_eq(result.errors.size(), 6)
	assert_eq(result.graph.lanes.size(), 2)
	assert_eq(result.graph.lanes[0].width, 4.0)
	assert_eq(result.graph.nodes[0].at, [-20.0, 0.2, 3.0])


func test_gap_does_not_create_a_turn() -> void:
	var result := Streets.build([Rect2(-40, -5, 30, 10), Rect2(-5, -20, 10, 40)])
	assert_eq(result.errors, [])
	var graph: Dictionary = result.graph
	assert_eq(graph.lanes.size(), 4)
	assert_eq(Traffic.route_path(graph, graph.lanes[0].nodes[0], graph.lanes[2].nodes[-1]), [])
