extends "res://addons/gut/test.gd"
func test_accepted_textures_shaders_and_profiles_match_pre_refactor_snapshot() -> void:
	var contract: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/visual_contract.json"))
	for path: String in contract.sha256:
		assert_eq(FileAccess.get_sha256("res://"+path),contract.sha256[path],path)
func test_environment_and_camera_keep_accepted_parameters() -> void:
	var world: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(world)
	assert_eq(world.camera.fov,49.0)
	assert_eq(world.camera.far,250.0)
	assert_eq(world.camera.position - world.player.position,Vector3(0,26,18))
	var environment: Environment
	for child in world.get_children():
		if child is WorldEnvironment: environment = child.environment
	assert_not_null(environment)
	assert_almost_eq(environment.ambient_light_energy,0.55,0.0001)
	assert_almost_eq(environment.ssao_intensity,2.25,0.0001)
	assert_almost_eq(environment.ssao_radius,0.95,0.0001)
	assert_false(environment.fog_enabled)
	assert_false(environment.glow_enabled)
	world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
func test_primitive_factory_preserves_collision_and_navigation_contract() -> void:
	var root: Node3D = add_child_autofree(Node3D.new())
	var factory = preload("res://scripts/presentation/primitive_factory.gd")
	var obstacle: Node3D = factory.block(root,"Cover",Vector3(3,2,1.2),Vector3(-36,1,69),Color("637680"))
	assert_true(obstacle is StaticBody3D)
	assert_true(obstacle.is_in_group("police_obstacle"))
	assert_eq((obstacle.get_child(1) as CollisionShape3D).shape.size,Vector3(3,2,1.2))
	var decoration: Node3D = factory.block(root,"Decoration",Vector3.ONE,Vector3.ZERO,Color.WHITE,false)
	assert_false(decoration is StaticBody3D)
	var ground: Node3D = factory.block(root,"Ground",Vector3(10,0.6,10),Vector3(0,-0.3,0),Color.WHITE)
	assert_false(ground.is_in_group("police_obstacle"))
