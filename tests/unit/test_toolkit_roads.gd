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

func test_turn_marks_only_real_arms_and_keeps_cuts_after_batch() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var plan := Roads.plan([{"id":"turn","points":[[0,-25],[0,0],[25,0]],"width":6}])
	Roads.build(root,plan)
	var stops := 0
	var cuts := 0
	var faces := 0
	for part in root.get_children():
		if part is MeshInstance3D: continue # Unbatched wear decals have shadows disabled.
		var mesh: Mesh = part.get_child(0).mesh
		faces += mesh.get_faces().size()
		if part.get_meta("road_part","") == "StopLine": stops += 1
		if part.name.begins_with("CurbCut"):
			cuts += 1
			assert_almost_eq(mesh.get_aabb().end.y,.154,.001)
		if part.get_meta("road_part","") == "Crosswalk":
			assert_true(Roads.rect(plan.segments[0]).has_point(Vector2(part.position.x,part.position.z)) or Roads.rect(plan.segments[1]).has_point(Vector2(part.position.x,part.position.z)))
	assert_eq(stops,2)
	assert_eq(cuts,4)
	assert_eq(root.find_children("*","CollisionShape3D",true,false).size(),0)
	preload("res://scripts/city_mesh_batch.gd").finish(root)
	var batched := 0
	for part in root.find_children("BatchedDecoration*","MeshInstance3D",true,false):
		batched += part.mesh.get_faces().size()
	assert_eq(batched,faces)

func test_t_junction_has_continuous_back_walk_and_no_phantom_crossing() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var plan := Roads.plan([{"id":"v","points":[[0,-22],[0,0]]},{"id":"h","points":[[-25,0],[25,0]]}])
	Roads.build(root,plan)
	var continuous := false
	var stops := 0
	for part in root.get_children():
		if part.get_meta("road_part","") == "StopLine": stops += 1
		if part.get_meta("road_part","") == "Sidewalk":
			var mesh: MeshInstance3D = part.get_child(0)
			var bounds := mesh.global_transform*mesh.get_aabb()
			if bounds.has_point(Vector3(0,.1,8.5)): continuous = true
	assert_true(continuous)
	assert_eq(stops,3)
