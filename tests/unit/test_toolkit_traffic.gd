extends "res://addons/gut/test.gd"
const Roads = preload("res://scripts/toolkit/road_builder.gd")
const Traffic = preload("res://scripts/toolkit/traffic_builder.gd")
func test_crossing_lanes_are_connected_and_keep_direction() -> void:
	var network := Roads.plan([{"id":"v","points":[[0,-30],[0,30]]},{"id":"h","points":[[-30,0],[30,0]]}])
	var graph := Traffic.plan(network)
	assert_eq(graph.errors.size(),0)
	assert_eq(graph.lanes.size(),4)
	assert_gt(Traffic.route_path(graph,"v:0:lane0:0","h:0:lane0:2").size(),2)
	assert_eq(graph.lanes[0].direction,[0.0,1.0])
	assert_eq(graph.lanes[1].direction,[0.0,-1.0])
	var astar := Traffic.astar(graph)
	assert_eq(astar.get_point_count(),graph.nodes.size())
func test_disconnected_and_invalid_routes_are_errors() -> void:
	var network := Roads.plan([{"id":"v","points":[[0,0],[0,20]]},{"id":"h","points":[[30,30],[50,30]]}])
	var graph := Traffic.plan(network,{"routes":[{"id":"gap","from":"v:0:lane0:0","to":"h:0:lane0:1"}]})
	assert_eq(graph.errors.size(),1)
	assert_eq(Traffic.route_path(graph,"missing","v:0:lane0:0"),[])
