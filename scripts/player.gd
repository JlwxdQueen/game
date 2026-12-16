extends CharacterBody3D

signal died

const WALK_SPEED := 6.0
const RUN_SPEED := 9.0
const ACCELERATION := 32.0
const MAX_HEALTH := 100
const PistolScript = preload("res://scripts/pistol.gd")

var driving := false
var camera: Camera3D
var model: Node3D
var body_shape: CapsuleShape3D
var pistol: Node3D
var health := MAX_HEALTH
var dead := false
var hurt_remaining := 0.0
var body_material: StandardMaterial3D


func _ready() -> void:
	name = "Player"
	build_body()
	pistol = PistolScript.new()
	add_child(pistol)
	floor_snap_length = 0.3


func build_body() -> void:
	body_shape = CapsuleShape3D.new()
	body_shape.radius = 0.35
	body_shape.height = 1.7
	var collider := CollisionShape3D.new()
	collider.shape = body_shape
	collider.position.y = 0.85
	add_child(collider)
	model = Node3D.new()
	add_child(model)
	add_box(Vector3(0.65, 1.05, 0.42), Vector3(0, 0.85, 0), Color("8d8159"))
	add_box(Vector3(0.46, 0.46, 0.46), Vector3(0, 1.6, 0), Color("b29b7b"))
	add_box(Vector3(0.23, 0.34, 0.29), Vector3(-0.19, 0.22, 0), Color("39494d"))
	add_box(Vector3(0.23, 0.34, 0.29), Vector3(0.19, 0.22, 0), Color("39494d"))


func add_box(size: Vector3, offset: Vector3, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	material.albedo_texture = load("res://assets/textures/ps2/fabric.png")
	material.uv1_triplanar = true
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if body_material == null:
		body_material = material
	mesh.material_override = material
	mesh.position = offset
	model.add_child(mesh)


func _physics_process(delta: float) -> void:
	if dead:
		return
	hurt_remaining = maxf(0.0, hurt_remaining - delta)
	body_material.albedo_color = Color("fff2de") if hurt_remaining > 0 else Color("8d8159")
	if driving:
		pistol.tick(delta)
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := Vector3(input.x, 0, input.y)
	var speed := RUN_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	velocity.x = move_toward(velocity.x, direction.x * speed, ACCELERATION * delta)
	velocity.z = move_toward(velocity.z, direction.z * speed, ACCELERATION * delta)
	if not is_on_floor():
		velocity.y -= 24.0 * delta
	else:
		velocity.y = -0.1
	move_and_slide()
	aim_at_mouse()
	pistol.tick(delta)


func aim_at_mouse() -> void:
	if camera == null:
		return
	var mouse := get_viewport().get_mouse_position()
	var origin := camera.project_ray_origin(mouse)
	var direction := camera.project_ray_normal(mouse)
	var point: Variant = Plane(Vector3.UP, global_position.y + PistolScript.SHOT_HEIGHT).intersects_ray(origin, direction)
	if point != null:
		var target: Vector3 = point
		target.y = global_position.y
		if global_position.distance_squared_to(target) > 0.05:
			look_at(target, Vector3.UP)


func set_driving(value: bool) -> void:
	if value:
		pistol.cancel_reload()
	driving = value
	visible = not value
	collision_layer = 0 if value else 1
	collision_mask = 0 if value else 1
	velocity = Vector3.ZERO


func take_damage(amount: int) -> void:
	if dead or driving or amount <= 0:
		return
	health = maxi(0, health - amount)
	hurt_remaining = 0.22
	if health == 0:
		dead = true
		velocity = Vector3.ZERO
		pistol.cancel_reload()
		pistol.visible = false
		model.rotation.z = PI / 2
		died.emit()


func restore_health(value: int = MAX_HEALTH) -> void:
	health = clampi(value, 1, MAX_HEALTH)
	dead = false
	hurt_remaining = 0.0
	model.rotation = Vector3.ZERO
	pistol.visible = true
	body_material.albedo_color = Color("8d8159")
