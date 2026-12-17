extends "res://addons/gut/test.gd"
var loaded: Node
func after_each() -> void:
	if is_instance_valid(loaded):
		loaded.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
func test_main_scene_boots() -> void:
	loaded = load("res://scenes/main.tscn").instantiate()
	add_child(loaded)
	assert_not_null(loaded.economy)
	assert_not_null(loaded.police)
	assert_true(loaded.management_ui.visible)
func test_art_demo_contains_no_game_session() -> void:
	loaded = load("res://scenes/demo/city_block.tscn").instantiate()
	add_child(loaded)
	assert_not_null(loaded.camera)
	assert_eq(loaded.camera.fov,49.0)
	var forbidden := [load("res://scripts/economy.gd"),load("res://scripts/missions.gd"),load("res://scripts/police.gd"),load("res://scripts/world.gd"),load("res://scripts/player.gd"),load("res://scripts/car.gd")]
	var has_gameplay := false
	for node in loaded.find_children("*","Node",true,false):
		has_gameplay = has_gameplay or node.get_script() in forbidden
	assert_false(has_gameplay,"Art demo must not boot a game session anywhere in its subtree")

func test_focused_actor_scenes_load() -> void:
	for name in ["pistol","combat","driving"]:
		var scene: Node = load("res://scenes/tests/"+name+"_lab.tscn").instantiate()
		add_child(scene)
		await get_tree().physics_frame
		assert_not_null(scene.camera)
		if name == "driving":
			assert_true(scene.car.occupied)
		else:
			assert_not_null(scene.player.pistol)
		scene.queue_free()
		await get_tree().process_frame
func test_integration_labs_load_existing_systems() -> void:
	for name in ["missions","economy","territories","logistics","police","population_session"]:
		var scene: Node = load("res://scenes/tests/"+name+"_lab.tscn").instantiate()
		add_child(scene)
		await get_tree().process_frame
		await get_tree().process_frame
		match name:
			"missions": assert_eq(scene.missions.active_id,"delivery")
			"economy": assert_true(scene.management_ui.visible)
			"territories": assert_true(scene.territory_map.visible)
			"logistics": assert_true(scene.logistics_ui.visible)
			"police": assert_true(scene.police.active())
			"population_session":
				assert_eq(scene.population_profile.car_limit, 2)
				assert_eq(scene.population_profile.walk_limit, 2)
				assert_false(scene.population.is_physics_processing())
		scene.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
