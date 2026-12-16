extends "res://addons/gut/test.gd"
const Toolkit = preload("res://scripts/toolkit/district_tool.gd")
const Export = preload("res://scripts/toolkit/scene_export.gd")
func config() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://resources/toolkit/examples/residential.json"))
func test_district_plan_is_repeatable_and_profiles_exist() -> void:
	var data := config()
	var before := data.duplicate(true)
	var first := Toolkit.plan(data)
	assert_true(first.ok,str(first.errors))
	assert_eq_deep(first,Toolkit.plan(data))
	assert_eq_deep(data,before)
	assert_eq(first.placements.size(),12)
	for profile in ["residential","commercial","chinatown","industrial","port","business"]:
		assert_true(FileAccess.file_exists("res://resources/toolkit/districts/"+profile+".json"))
func test_export_preserves_manual_nodes_and_refuses_unrelated_scenes() -> void:
	var data := config()
	var plan := Toolkit.plan(data)
	var first := Toolkit.build(self,data,plan)
	var manual := Node3D.new()
	manual.name = "HandPlaced"
	manual.position = Vector3(3,4,5)
	first.get_node("Manual").add_child(manual)
	var path := "res://.toolkit-cache/test-preserve.tscn"
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	assert_true(Export.save(first,path).ok)
	first.free()
	var second := Toolkit.build(self,data,plan)
	assert_true(Export.save(second,path).ok)
	assert_eq(second.get_node("Manual/HandPlaced").position,Vector3(3,4,5))
	second.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var scene := Export.skeleton(self)
	assert_false(Export.save(scene,"res://scenes/main.tscn").ok)
	assert_false(Export.safe_path("res://../outside.tscn"))
	scene.free()
func test_malformed_and_overlapping_config_returns_errors() -> void:
	assert_false(Toolkit.plan({"zones":[]}).ok)
	assert_false(Toolkit.plan({"roads":[{"points":[[0,"x"],[0,2]]}]}).ok)
	var data := config()
	data.lots[1].at = data.lots[0].at.duplicate()
	data.lots[1].zone = data.lots[0].zone
	assert_false(Toolkit.plan(data).ok)
