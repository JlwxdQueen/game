extends "res://addons/gut/test.gd"

const Player = preload("res://scripts/player.gd")
const Bindings = preload("res://scripts/core/input_bindings.gd")
const DEFAULT_COLOR := Color("8d8159")
const HURT_COLOR := Color("fff2de")

var player: CharacterBody3D
var other: CharacterBody3D


func before_each() -> void:
	Bindings.configure()
	player = Player.new()
	other = Player.new()
	add_child_autofree(player)
	add_child_autofree(other)
	other.position = Vector3(20, 0, 0)
	player.set_physics_process(false)
	other.set_physics_process(false)


func _mesh(material: StandardMaterial3D) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.material_override = material
	return mesh


func test_default_geometry_material_and_body_contract() -> void:
	assert_eq(player.model.get_child_count(), 4)
	var torso: MeshInstance3D = player.model.get_child(0)
	assert_eq(torso.mesh.size, Vector3(0.65, 1.05, 0.42))
	assert_eq(torso.position, Vector3(0, 0.85, 0))
	assert_eq(torso.material_override, player.body_material)
	assert_eq(player.body_material.albedo_color, DEFAULT_COLOR)
	assert_eq(player.body_material.albedo_texture.resource_path, "res://assets/textures/ps2/fabric.png")
	assert_almost_eq(player.body_material.roughness, 0.95, 0.0001)
	assert_almost_eq(player.body_shape.radius, 0.35, 0.0001)
	assert_almost_eq(player.body_shape.height, 1.7, 0.0001)
	assert_eq(player.pistol.get_parent(), player)
	assert_ne(player.body_material, other.body_material)
	player.build_body()
	assert_eq(player.find_children("*", "CollisionShape3D", true, false).size(), 1)
	assert_eq(player.model.get_child_count(), 4)


func test_default_hurt_death_restore_and_driving() -> void:
	player.take_damage(25)
	player.set_physics_process(true)
	await wait_physics_frames(2)
	player.set_physics_process(false)
	assert_eq(player.health, 75)
	assert_eq(player.body_material.albedo_color, HURT_COLOR)
	assert_eq(other.body_material.albedo_color, DEFAULT_COLOR)
	player.set_physics_process(true)
	await wait_physics_frames(20)
	player.set_physics_process(false)
	assert_eq(player.body_material.albedo_color, DEFAULT_COLOR)
	watch_signals(player)
	player.take_damage(75)
	assert_true(player.dead)
	assert_signal_emitted(player, "died")
	assert_almost_eq(player.model.rotation.z, PI / 2, 0.0001)
	assert_false(player.pistol.visible)
	player.restore_health(80)
	assert_eq(player.health, 80)
	assert_false(player.dead)
	assert_eq(player.model.rotation, Vector3.ZERO)
	assert_eq(player.body_material.albedo_color, DEFAULT_COLOR)
	assert_true(player.pistol.visible)
	player.set_driving(true)
	assert_false(player.model.is_visible_in_tree())
	assert_false(player.pistol.is_visible_in_tree())
	assert_eq(player.collision_layer, 0)
	assert_eq(player.collision_mask, 0)
	player.take_damage(10)
	assert_eq(player.health, 80)
	player.set_driving(false)
	assert_true(player.model.is_visible_in_tree())
	assert_true(player.pistol.is_visible_in_tree())
	assert_eq(player.collision_layer, 1)
	assert_eq(player.collision_mask, 1)


func test_replacement_isolated_shared_material_and_preserved_actor() -> void:
	var shape: CapsuleShape3D = player.body_shape
	var pistol: Node3D = player.pistol
	var pivot: Node3D = player.model
	var rid := player.get_rid()
	var before := player.global_transform
	pistol.magazine = 3
	var shared := StandardMaterial3D.new()
	shared.albedo_color = Color("416280")
	var first := _mesh(shared)
	var second := _mesh(shared)
	assert_true(player.replace_visual(first, first))
	assert_true(other.replace_visual(second, second))
	assert_eq(player.model, pivot)
	assert_eq(pivot.get_child_count(), 1)
	assert_eq(first.material_override, player.body_material)
	assert_ne(player.body_material, other.body_material)
	assert_ne(player.body_material, shared)
	player.take_damage(25)
	player.set_physics_process(true)
	await wait_physics_frames(2)
	player.set_physics_process(false)
	assert_eq(player.body_material.albedo_color, HURT_COLOR)
	assert_eq(other.body_material.albedo_color, shared.albedo_color)
	player.take_damage(75)
	assert_true(player.dead)
	var body_transform := player.global_transform
	var new_model := Node3D.new()
	var surface_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.material = shared
	surface_mesh.mesh = box
	new_model.add_child(surface_mesh)
	assert_true(player.replace_visual(new_model, surface_mesh, 0))
	assert_eq(player.model, pivot)
	assert_almost_eq(pivot.rotation.z, PI / 2, 0.0001)
	assert_eq(surface_mesh.get_surface_override_material(0), player.body_material)
	assert_eq(box.material, shared)
	assert_ne(player.body_material, shared)
	player.restore_health()
	assert_eq(player.body_material.albedo_color, shared.albedo_color)
	assert_eq(pivot.rotation, Vector3.ZERO)
	player.set_driving(true)
	player.restore_default_visual()
	assert_false(player.model.is_visible_in_tree())
	assert_eq(player.model.get_child_count(), 4)
	player.set_driving(false)
	assert_true(player.model.is_visible_in_tree())
	assert_eq(player.body_material.albedo_color, DEFAULT_COLOR)
	assert_eq(player.get_rid(), rid)
	assert_eq(player.body_shape, shape)
	assert_eq(player.pistol, pistol)
	assert_eq(pistol.magazine, 3)
	assert_eq(player.global_transform, body_transform)
	assert_eq(before.basis, player.global_transform.basis)
	assert_eq(player.find_children("*", "CollisionShape3D", true, false).size(), 1)
	assert_eq(player.get_node("Pistol"), pistol)


func test_invalid_replacement_does_not_remove_existing_visual() -> void:
	var original: StandardMaterial3D = player.body_material
	var bad := Node3D.new()
	var mesh := _mesh(original)
	bad.add_child(mesh)
	bad.add_child(StaticBody3D.new())
	assert_false(player.replace_visual(bad, mesh))
	assert_eq(bad.get_parent(), null)
	assert_eq(player.model.get_child_count(), 4)
	assert_eq(player.body_material, original)
	bad.free()
	var no_material := MeshInstance3D.new()
	no_material.mesh = BoxMesh.new()
	assert_false(player.replace_visual(no_material, no_material))
	assert_eq(player.model.get_child_count(), 4)
	no_material.free()
