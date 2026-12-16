extends "res://addons/gut/test.gd"
const Toolkit = preload("res://scripts/toolkit/district_tool.gd")
const Validator = preload("res://scripts/toolkit/world_validator.gd")
func config() -> Dictionary:
	return {"preview_environment":false,"roads":[{"id":"street","points":[[0,-30],[0,30]]}],"zones":{"yard":{"kind":"courtyard","rect":[10,10,20,20]}},"placements":[{"id":"seat","asset":"bench","zone":"yard","at":[20,0,20]}]}
func scene() -> Node3D:
	var data := config()
	var root := Toolkit.build(self,data,Toolkit.plan(data))
	autofree(root)
	return root
func test_reports_floating_objects_with_id_and_coordinates() -> void:
	var root := scene()
	assert_true(Validator.inspect(root).ok)
	root.get_node("Generated/seat").position.y = 3
	var report := Validator.inspect(root)
	assert_false(report.ok)
	assert_true(report.errors.any(func(e): return e.get("id","") == "seat" and e.get("at",[]).size()==3 and "floating" in str(e.get("message",""))))
func test_reports_missing_collision_and_material_budget() -> void:
	var root := scene()
	var ground := root.get_node("Generated/Ground")
	ground.get_child(1).disabled = true
	var data: Dictionary = root.get_meta("toolkit_config").duplicate(true)
	data.budgets = {"materials":1}
	root.set_meta("toolkit_config",data)
	var report := Validator.inspect(root)
	assert_false(report.ok)
	assert_true(report.errors.any(func(e): return "collision" in str(e.get("message",""))))
	assert_true(report.errors.any(func(e): return e.get("message","") == "materials budget exceeded"))
func test_malformed_nested_input_never_reaches_generation() -> void:
	for data in [{"traffic":{"parking":null}},{"scatter":[{"assets":null}]},{"placements":[{"at":[0,0,0],"scale":0}]},{"roads":[{"id":"bad","points":[[0,0],[0,2]],"width":{}}]},{"zones":{"bad":null}}]:
		assert_false(Toolkit.plan(data).ok,str(data))
	var data := config()
	data.placements[0].options = {"width":null}
	assert_false(Toolkit.plan(data).ok)
func test_objects_inside_buildings_and_over_budget_fail() -> void:
	var data := config()
	data.placements.append(data.placements[0].duplicate(true))
	data.placements[1].id = "overlap"
	assert_false(Toolkit.plan(data).ok)
	data = config()
	data.budgets = {"placements":0}
	assert_false(Toolkit.plan(data).ok)

func test_detects_moved_visuals_and_colliders_even_if_placement_origin_is_unchanged() -> void:
	var root := scene()
	var item := root.get_node("Generated/seat")
	for visual in item.find_children("*","MeshInstance3D",true,false): visual.position.y += 3
	assert_false(Validator.inspect(root).ok)
	var body := StaticBody3D.new()
	body.name = "UnregisteredObstacle"
	root.get_node("Manual").add_child(body)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	body.add_child(shape)
	var report := Validator.inspect(root)
	assert_true(report.errors.any(func(e): return "Actual collider blocks carriageway" in str(e.get("message",""))))
