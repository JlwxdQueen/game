extends StaticBody3D

const MAX_HEALTH := 100
const RECOVERY_SECONDS := 2.0

var health := MAX_HEALTH
var hits := 0
var knockdowns := 0
var recovery_remaining := 0.0
var flash_remaining := 0.0
var model: Node3D
var board_material: StandardMaterial3D
var label: Label3D


func _ready() -> void:
	name = "ShootingTarget"
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.35, 1.65, 0.5)
	collider.shape = shape
	collider.position.y = 1.3
	add_child(collider)
	model = Node3D.new()
	add_child(model)
	add_box(Vector3(1.65, 0.15, 1.1), Vector3(0, 0.075, 0), Color("323c47"))
	add_box(Vector3(0.18, 0.6, 0.18), Vector3(0, 0.38, 0), Color("5d6267"))
	var board := add_box(Vector3(1.35, 1.65, 0.5), Vector3(0, 1.3, 0), Color("ef8341"))
	board_material = board.material_override as StandardMaterial3D
	for side in [-1, 1]:
		add_box(Vector3(0.75, 0.85, 0.025), Vector3(0, 1.3, side * 0.26), Color("f6dfb4"))
		add_box(Vector3(0.28, 0.32, 0.025), Vector3(0, 1.3, side * 0.28), Color("b64c32"))
	label = Label3D.new()
	label.position.y = 2.65
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48
	label.pixel_size = 0.01
	label.modulate = Color("fff0d3")
	add_child(label)
	update_label()


func add_box(size: Vector3, offset: Vector3, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	mesh.material_override = material
	mesh.position = offset
	model.add_child(mesh)
	return mesh


func take_damage(amount: int) -> void:
	if health == 0:
		return
	health = maxi(0, health - amount)
	hits += 1
	flash_remaining = 0.12
	if health == 0:
		knockdowns += 1
		recovery_remaining = RECOVERY_SECONDS
		collision_layer = 0
		model.scale.y = 0.12
	update_label()


func tick(delta: float) -> void:
	flash_remaining = maxf(0.0, flash_remaining - delta)
	board_material.albedo_color = Color("fff2ca") if flash_remaining > 0 else Color("ef8341")
	if recovery_remaining > 0.0:
		recovery_remaining = maxf(0.0, recovery_remaining - delta)
		if recovery_remaining == 0.0:
			health = MAX_HEALTH
			collision_layer = 1
			model.scale = Vector3.ONE
			update_label()


func update_label() -> void:
	label.text = "МИШЕНЬ · %d / %d" % [health, MAX_HEALTH] if health > 0 else "СБИТА!"


func reset_target() -> void:
	health = MAX_HEALTH
	hits = 0
	knockdowns = 0
	recovery_remaining = 0.0
	flash_remaining = 0.0
	collision_layer = 1
	model.scale = Vector3.ONE
	board_material.albedo_color = Color("ef8341")
	update_label()
