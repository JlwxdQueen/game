extends "res://addons/gut/test.gd"
func test_accepted_textures_shaders_and_profiles_match_pre_refactor_snapshot() -> void:
	var contract: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/visual_contract.json"))
	for path: String in contract.sha256:
		assert_eq(FileAccess.get_sha256("res://"+path),contract.sha256[path],path)
func test_environment_and_camera_keep_accepted_parameters() -> void:
	var world: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(world)
	assert_true(world.player.model.has_node("HarborD/Adult/Skeleton3D/Harbor"))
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


const HERO_PATH := "res://scenes/characters/harbor.tscn"
const RIG := ^"Adult/Skeleton3D"


func test_hero_import_budget_and_skin() -> void:
	var hero = load(HERO_PATH).instantiate()
	add_child_autofree(hero)
	var skeleton: Skeleton3D = hero.get_node(RIG)
	var body: MeshInstance3D = skeleton.get_node("Harbor")
	assert_eq(body.get_node(body.skeleton), skeleton)
	assert_eq(skeleton.get_bone_count(), 22)
	assert_eq(skeleton.get_bone_parent(skeleton.find_bone("root")), -1)
	assert_lt(skeleton.get_bone_global_rest(skeleton.find_bone("toe_L")).origin.z, -0.1)
	assert_eq(body.skin.get_bind_count(), 22)
	assert_eq(body.mesh.get_surface_count(), 1)
	assert_almost_eq(body.get_aabb().position.y, 0.0, 0.001)
	assert_almost_eq(body.get_aabb().size.y, 1.78, 0.005)
	var texture: Texture2D = body.get_active_material(0).albedo_texture
	assert_eq(texture.get_size(), Vector2(512, 512))
	assert_true(texture.get_image().has_mipmaps())
	var arrays := body.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	assert_between(indices.size(), 3, 4000 * 3)
	assert_eq(indices.size() % 3, 0)
	assert_eq(arrays[Mesh.ARRAY_TEX_UV].size(), vertices.size())
	assert_eq(arrays[Mesh.ARRAY_WEIGHTS].size(), vertices.size() * 4)
	for index in indices:
		if index < 0 or index >= vertices.size():
			fail_test("Invalid triangle index")
			return
	var blended := 0
	for i in vertices.size():
		var uv: Vector2 = arrays[Mesh.ARRAY_TEX_UV][i]
		var normal: Vector3 = arrays[Mesh.ARRAY_NORMAL][i]
		if not vertices[i].is_finite() or not normal.is_normalized() or not Rect2(0, 0, 1, 1).has_point(uv):
			fail_test("Invalid vertex %d" % i)
			return
		var total := 0.0
		var influences := 0
		for j in range(4 * i, 4 * i + 4):
			var weight: float = arrays[Mesh.ARRAY_WEIGHTS][j]
			var bind: int = arrays[Mesh.ARRAY_BONES][j]
			if weight < 0 or bind < 0 or bind >= body.skin.get_bind_count():
				fail_test("Invalid skin at %d" % i)
				return
			influences += int(weight > 0)
			total += weight
		if not is_finite(total) or absf(total - 1.0) > 0.0001:
			fail_test("Invalid weight sum at %d" % i)
			return
		blended += int(influences > 1)
	assert_gt(blended, 0)


func test_shared_library_drives_both_outfits_independently() -> void:
	var hero = load(HERO_PATH).instantiate()
	var variant = ResourceLoader.load(HERO_PATH, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE).instantiate()
	add_child_autofree(hero)
	add_child_autofree(variant)
	var first: Skeleton3D = hero.get_node(RIG)
	var second: Skeleton3D = variant.get_node(RIG)
	var mesh: MeshInstance3D = second.get_node("Harbor")
	# Widen the dressed torso without changing joints, skin or the original mesh.
	var arrays := mesh.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var changed := 0
	for i in points.size():
		var p := points[i]
		var factor := maxf(0.0, 1.0 - absf(p.y - 1.16) / 0.3)
		if factor > 0.0 and absf(p.x) < 0.245:
			points[i].x *= 1.0 + factor * 0.06
			changed += 1
	assert_gt(changed, 0)
	arrays[Mesh.ARRAY_VERTEX] = points
	var wider := ArrayMesh.new()
	wider.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var fabric := mesh.get_active_material(0).duplicate() as StandardMaterial3D
	mesh.mesh = wider
	fabric.albedo_color = Color("899e80")
	mesh.set_surface_override_material(0, fabric)
	assert_ne(first.get_node("Harbor").get_active_material(0), fabric)
	for i in first.get_bone_count():
		assert_eq(first.get_bone_name(i), second.get_bone_name(i))
		assert_eq(first.get_bone_parent(i), second.get_bone_parent(i))
		assert_eq(first.get_bone_rest(i), second.get_bone_rest(i))
	for path in ["RightHand/grip_R", "LeftHand/grip_L", "Belt/holster"]:
		assert_eq(first.get_node(path).global_transform, second.get_node(path).global_transform)
	var clip := Animation.new()
	for bone in ["hand_R", "shin_L"]:
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, NodePath("Adult/Skeleton3D:" + bone))
		var rest := first.get_bone_pose_rotation(first.find_bone(bone))
		clip.rotation_track_insert_key(track, 0.0, rest)
		clip.rotation_track_insert_key(track, 1.0, rest * Quaternion(Vector3.RIGHT, 0.6))
	var library := AnimationLibrary.new()
	library.add_animation("probe", clip)
	var grip: Marker3D = first.get_node("RightHand/grip_R")
	var origin := grip.global_position
	var toe := first.find_bone("toe_L")
	var before := first.get_bone_global_pose(toe).origin
	for actor in [hero, variant]:
		var animator: AnimationPlayer = actor.get_node("AnimationPlayer")
		animator.add_animation_library("qa", library)
		animator.play("qa/probe")
		animator.advance(0.75)
		await get_tree().process_frame
		if actor == hero:
			assert_gt(grip.global_position.distance_to(origin), 0.01)
			assert_gt(first.get_bone_global_pose(toe).origin.distance_to(before), 0.05)
			assert_eq(second.get_bone_global_pose(toe).origin, before)
		animator.pause()
	assert_eq(first.get_bone_global_pose(toe), second.get_bone_global_pose(toe))
	assert_eq(grip.global_position, second.get_node("RightHand/grip_R").global_position)
