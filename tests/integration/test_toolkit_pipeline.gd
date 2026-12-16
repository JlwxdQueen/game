extends "res://addons/gut/test.gd"
const Toolkit = preload("res://scripts/toolkit/district_tool.gd")
const Validator = preload("res://scripts/toolkit/world_validator.gd")
const Export = preload("res://scripts/toolkit/scene_export.gd")
func config() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://resources/toolkit/examples/residential.json"))
func test_all_district_profiles_use_available_assets() -> void:
	for profile in ["residential","commercial","chinatown","industrial","port","business"]:
		var data := config()
		data.profile = profile
		var description := Toolkit.plan(data)
		assert_true(description.ok,profile+": "+str(description.errors))
func test_batch_preserves_collisions_metadata_and_native_reload() -> void:
	var data := config()
	var scene := Toolkit.build(self,data,Toolkit.plan(data))
	var before := Validator.inspect(scene)
	preload("res://scripts/city_mesh_batch.gd").finish(scene.get_node("Generated"))
	await get_tree().process_frame
	var after := Validator.inspect(scene)
	assert_true(after.ok,str(after.errors))
	assert_eq(after.counts.colliders,before.counts.colliders)
	assert_eq(after.counts.multimesh_instances,before.counts.multimesh_instances)
	assert_lt(after.counts.meshes,before.counts.meshes/2)
	var path := "res://.toolkit-cache/pipeline.tscn"
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	assert_true(Export.save(scene,path).ok)
	scene.free()
	var packed: PackedScene = ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
	var copy: Node3D = packed.instantiate()
	add_child(copy)
	var reloaded := Validator.inspect(copy)
	assert_true(reloaded.ok,str(reloaded.errors))
	assert_eq_deep(reloaded.counts,after.counts)
	copy.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
func test_checked_in_example_loads_without_session_or_generator_scripts() -> void:
	var packed: PackedScene = load("res://scenes/generated/toolkit_block.tscn")
	var scene: Node3D = packed.instantiate()
	add_child_autofree(scene)
	var report := Validator.inspect(scene)
	assert_true(report.ok,str(report.errors))
	assert_null(scene.get_node_or_null("Player"))
	assert_eq(scene.get_node("Manual").get_child_count(),0)
	assert_null(scene.get_node("Generated/building_wn").get_script())
