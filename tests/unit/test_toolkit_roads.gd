extends "res://addons/gut/test.gd"
const Roads = preload("res://scripts/toolkit/road_builder.gd")
func test_crossing_and_turn_control_points() -> void:
	var plan := Roads.plan([{"id":"v","points":[[0,-30],[0,30]]},{"id":"h","points":[[-30,0],[30,0]]}])
	assert_eq(plan.errors.size(),0)
	assert_eq(plan.segments.size(),2)
	assert_eq(plan.crossings.size(),1)
	assert_eq(plan.crossings[0].at,[0.0,0.0])
	assert_true(Roads.rect(plan.segments[0]).has_point(Vector2(6,0)))
	var turn := Roads.plan([{"id":"turn","points":[[0,0],[0,20],[20,20]]}])
	assert_eq(turn.crossings.size(),1)
func test_diagonal_zero_and_overlap_are_explicit_errors() -> void:
	assert_gt(Roads.plan([{"id":"a","points":[[0,0],[10,10]]}]).errors.size(),0)
	assert_gt(Roads.plan([{"id":"a","points":[[0,0],[0,0]]}]).errors.size(),0)
	assert_gt(Roads.plan([{"id":"a","points":[[0,0],[0,20]]},{"id":"b","points":[[0,5],[0,30]]}]).errors.size(),0)
func test_geometry_does_not_cover_crossing_with_sidewalk() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var plan := Roads.plan([{"id":"v","points":[[0,-20],[0,20]]},{"id":"h","points":[[-20,0],[20,0]]}])
	Roads.build(root,plan)
	assert_gt(root.get_child_count(),20)
	for node in root.get_children():
		if str(node.name).begins_with("Sidewalk"):
			assert_gt(maxf(absf(node.position.x),absf(node.position.z)),7.0)
