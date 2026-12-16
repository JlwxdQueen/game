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

func test_junction_union_has_no_coplanar_overlaps_and_templates_work() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var plan := Roads.plan([{"id":"v","template":"street_2lane","points":[[0,-20],[0,20]]},{"id":"h","points":[[-20,0],[20,0]]}])
	Roads.build(root,plan)
	var areas: Array[Rect2] = []
	for node in root.get_children():
		if node.has_meta("road_id"):
			var size: Vector3 = node.get_child(0).mesh.size
			var area := Rect2(Vector2(node.position.x-size.x/2,node.position.z-size.z/2),Vector2(size.x,size.z))
			for other in areas: assert_false(other.intersection(area).has_area())
			areas.append(area)
	assert_eq(plan.segments[0].lanes,2)
func test_optional_furniture_reuses_existing_intersection_models() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var plan := Roads.plan([{"id":"v","furniture":true,"points":[[0,-20],[0,20]]},{"id":"h","points":[[-20,0],[20,0]]}])
	Roads.build(root,plan)
	assert_not_null(root.get_node_or_null("IntersectionFurniture"))
	assert_gt(root.find_children("*","StaticBody3D",true,false).size(),0)
