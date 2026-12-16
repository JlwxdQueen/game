extends CharacterBody3D

# Arcade motion: persistent lateral velocity gives a controllable slide.
const MAX_FORWARD_SPEED := 22.0
const MAX_REVERSE_SPEED := 8.0
const ENGINE_ACCELERATION := 12.0
const BRAKE_DECELERATION := 24.0
const ROLLING_DRAG := 3.0
const NORMAL_GRIP := 7.0
const DRIFT_GRIP := 1.5

var occupied := false
var steering_angle := 0.0
var front_wheels: Array[Node3D] = []


func _ready() -> void:
	name = "Car"
	floor_snap_length = 0.4
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9, 1.35, 4.0)
	collider.shape = shape
	collider.position.y = 0.675
	add_child(collider)
	add_box(Vector3(1.9, 0.65, 4.0), Vector3(0, 0.75, 0), Color("3c5365"))
	add_box(Vector3(1.62, 0.65, 1.85), Vector3(0, 1.38, 0.12), Color("526b7a"))
	add_box(Vector3(1.46, 0.46, 0.05), Vector3(0, 1.42, -0.83), Color("193b54"))
	add_box(Vector3(1.46, 0.46, 0.05), Vector3(0, 1.42, 1.07), Color("193b54"))
	add_box(Vector3(0.45, 0.17, 0.06), Vector3(-0.61, 0.79, -2.02), Color("fff2b0"))
	add_box(Vector3(0.45, 0.17, 0.06), Vector3(0.61, 0.79, -2.02), Color("fff2b0"))
	add_box(Vector3(0.4, 0.17, 0.06), Vector3(-0.64, 0.79, 2.02), Color("d73537"))
	add_box(Vector3(0.4, 0.17, 0.06), Vector3(0.64, 0.79, 2.02), Color("d73537"))
	for x in [-1.0, 1.0]:
		for z in [-1.25, 1.25]:
			var wheel := Node3D.new()
			wheel.position = Vector3(x, 0.34, z)
			add_child(wheel)
			add_box(Vector3(0.25, 0.65, 0.72), Vector3.ZERO, Color("18212a"), wheel)
			if z < 0:
				front_wheels.append(wheel)


func add_box(size: Vector3, offset: Vector3, color: Color, parent: Node3D = self) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var paint := color.b > color.r * 1.15 and color.b > color.g * 1.05
	var kind := "car_paint" if paint else "rubber"
	mesh.material_override = preload("res://scripts/city_materials.gd").get_material(kind, color)
	mesh.position = offset
	parent.add_child(mesh)


func _physics_process(delta: float) -> void:
	var forward := -global_transform.basis.z
	var right := global_transform.basis.x
	var speed := velocity.dot(forward)
	var lateral_speed := velocity.dot(right)
	var throttle := Input.get_axis("move_back", "move_forward") if occupied else 0.0
	var steering := Input.get_axis("move_right", "move_left") if occupied else 0.0
	var drifting := occupied and Input.is_action_pressed("handbrake")
	if throttle != 0.0:
		var acceleration := BRAKE_DECELERATION if speed * throttle < -0.5 else ENGINE_ACCELERATION
		speed = move_toward(speed, throttle * (MAX_FORWARD_SPEED if throttle > 0 else MAX_REVERSE_SPEED), acceleration * delta)
	else:
		speed = move_toward(speed, 0.0, ROLLING_DRAG * delta)
	if drifting:
		speed = move_toward(speed, 0.0, 4.0 * delta)
	var steering_strength := minf(absf(speed) / 5.0, 1.0)
	var turn_rate := 1.7 if drifting else 1.25
	rotation.y += steering * steering_strength * signf(speed) * turn_rate * delta
	# Keep part of the old direction rather than immediately rotating all velocity.
	var desired_horizontal := forward * speed + right * lateral_speed
	forward = -global_transform.basis.z
	right = global_transform.basis.x
	var new_speed := desired_horizontal.dot(forward)
	var new_lateral := desired_horizontal.dot(right)
	var grip := DRIFT_GRIP if drifting else NORMAL_GRIP
	new_lateral = move_toward(new_lateral, 0.0, absf(new_lateral) * grip * delta + 0.03)
	var horizontal := forward * new_speed + right * new_lateral
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if is_on_floor():
		velocity.y = -0.1
	else:
		velocity.y -= 24.0 * delta
	move_and_slide()
	steering_angle = lerpf(steering_angle, steering * 0.45, minf(delta * 10.0, 1.0))
	for wheel in front_wheels:
		wheel.rotation.y = steering_angle


func speed_kmh() -> int:
	return roundi(Vector2(velocity.x, velocity.z).length() * 3.6)
