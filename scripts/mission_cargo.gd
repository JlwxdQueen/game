extends StaticBody3D

signal destroyed

const MAX_HEALTH := 50
var health := MAX_HEALTH
var label: Label3D


func _ready() -> void:
	name = "MissionCargo"
	# Layer 2 is hit by bullet rays, but does not collide with the carrying car.
	collision_layer = 2
	collision_mask = 0
	var box := BoxMesh.new()
	box.size = Vector3(1.0, 0.9, 1.1)
	var visual := MeshInstance3D.new()
	visual.mesh = box
	visual.position.y = 0.95
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("d5a755")
	visual.material_override = material
	add_child(visual)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	collider.shape = shape
	collider.position = visual.position
	add_child(collider)
	label = Label3D.new()
	label.position.y = 1.8
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 40
	label.pixel_size = 0.008
	add_child(label)
	update_label()


func take_damage(amount: int) -> void:
	if health == 0 or amount <= 0:
		return
	health = maxi(0, health - amount)
	update_label()
	if health == 0:
		collision_layer = 0
		visible = false
		destroyed.emit()


func update_label() -> void:
	label.text = "ГРУЗ · %d / %d" % [health, MAX_HEALTH]
