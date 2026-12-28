extends CharacterBody3D

# Arcade road car: front-axle steering and rear-axle trajectory.
# Keep a CharacterBody3D and its public velocity/transform contract.
const MAX_FORWARD_SPEED := 22.0
const MAX_REVERSE_SPEED := 8.0
# Effective automatic gearing: strong launch, less tractive force at speed.
const ENGINE_ACCELERATION := 6.4
const MID_GEAR_ACCELERATION := 3.8
const HIGH_GEAR_ACCELERATION := 2.0
const REVERSE_ACCELERATION := 5.0
const BRAKE_DECELERATION := 24.0
const ROLLING_DRAG := 3.0
const NORMAL_GRIP := 7.0
const DRIFT_GRIP := 0.85
const HANDBRAKE_DECELERATION := 3.8
const GRIP_RECOVERY_RATE := 3.0
const DRIFT_MAX_YAW := 1.45
const FRONT_AXLE := -1.52
const REAR_AXLE := 1.49
const WHEELBASE := REAR_AXLE - FRONT_AXLE
const MAX_STEER := 0.65
const STEER_RESPONSE := 12.0
const TRACK := 1.74
const CHASSIS_CLEARANCE := 0.30
const SUSPENSION_TRAVEL := 0.23
const SUSPENSION_STIFFNESS := 88.0
const SUSPENSION_DAMPING := 17.0
const CONTACT_RISE := 0.34
const CONTACT_DROP := 0.65
const HeroSedanVisual = preload("res://assets/models/hero_sedan/hero_sedan_visual.tscn")
# Same body envelope as the parked version (mirrors and bumper lips excluded).
const BODY_SIZE := Vector3(1.96, 1.43, 5.22)

const InputBindings = preload("res://scripts/core/input_bindings.gd")

var _wait_for_neutral_input := false
var occupied := false
var steering_angle := 0.0
var _last_yaw_rate := 0.0
var _slide_recovery := 0.0
var front_wheels: Array[Node3D] = []
var wheels: Array[Node3D] = []
var wheel_rest: Array[Vector3] = []
var wheel_ground: Array[float] = [0.0, 0.0, 0.0, 0.0]
var wheel_contact: Array[bool] = [false, false, false, false]
var _visual: Node3D


func _ready() -> void:
	name = "Car"
	floor_snap_length = 0.0
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = BODY_SIZE - Vector3(0, CHASSIS_CLEARANCE, 0)
	collider.shape = shape
	collider.position.y = (BODY_SIZE.y + CHASSIS_CLEARANCE) * 0.5
	add_child(collider)
	_visual = HeroSedanVisual.instantiate() as Node3D
	_visual.name = "Visual"
	add_child(_visual)
	front_wheels.assign([_visual.get_node("FrontLeft"), _visual.get_node("FrontRight")])
	wheels.assign([front_wheels[0], front_wheels[1], _visual.get_node("RearLeft"), _visual.get_node("RearRight")])
	for wheel in wheels:
		wheel_rest.append(wheel.position)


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


func reset_motion() -> void:
	velocity = Vector3.ZERO
	steering_angle = 0.0
	_last_yaw_rate = 0.0
	_slide_recovery = 0.0
	_visual.rotation = Vector3.ZERO
	for i in wheels.size():
		wheels[i].position = wheel_rest[i]
		wheels[i].rotation = Vector3.ZERO
		wheel_contact[i] = false
		wheel_ground[i] = global_position.y
	block_held_movement()


func block_held_movement() -> void:
	_wait_for_neutral_input = InputBindings.movement_held()


# Smooth torque bands avoid an abrupt step in acceleration at a shift.
# This is an arcade approximation, not a gearbox/RPM simulation.
func _drive_acceleration(speed: float, throttle: float) -> float:
	if throttle < 0.0:
		return REVERSE_ACCELERATION
	var low_to_mid := smoothstep(5.5, 8.0, maxf(speed, 0.0))
	var mid_to_high := smoothstep(12.5, 15.0, maxf(speed, 0.0))
	return lerpf(lerpf(ENGINE_ACCELERATION, MID_GEAR_ACCELERATION, low_to_mid),
		HIGH_GEAR_ACCELERATION, mid_to_high)


func _slide_velocity(momentum: Vector3, delta: float) -> Vector3:
	# Projection into the new body frame only removes lateral speed; it
	# never redirects all of the old momentum forward or creates energy.
	var forward := -global_transform.basis.z
	var right := global_transform.basis.x
	return forward * momentum.dot(forward) + right * momentum.dot(right) * exp(-DRIFT_GRIP * delta)


func _physics_process(delta: float) -> void:
	var forward := -global_transform.basis.z
	var right := global_transform.basis.x
	var momentum := Vector3(velocity.x, 0, velocity.z)
	var speed := momentum.dot(forward)
	var previous_speed := speed
	var lateral_speed := momentum.dot(right) + _last_yaw_rate * REAR_AXLE * (1.0 - _slide_recovery)
	if velocity.length_squared() < 0.01:
		lateral_speed = 0.0
	if _wait_for_neutral_input:
		_wait_for_neutral_input = InputBindings.movement_held()
	var accepting_input := occupied and not _wait_for_neutral_input
	var throttle := Input.get_axis("move_back", "move_forward") if accepting_input else 0.0
	var steering := Input.get_axis("move_right", "move_left") if accepting_input else 0.0
	var drifting := accepting_input and Input.is_action_pressed("handbrake")
	if drifting:
		# The handbrake wins over either direction of throttle. Apply it
		# to the magnitude of the real XZ velocity (not just one component).
		_slide_recovery = 1.0
		speed = momentum.move_toward(Vector3.ZERO, HANDBRAKE_DECELERATION * delta).dot(forward)
	else:
		_slide_recovery = move_toward(_slide_recovery, 0.0, GRIP_RECOVERY_RATE * delta)
		if throttle != 0.0:
			var acceleration := BRAKE_DECELERATION if speed * throttle < -0.5 else _drive_acceleration(speed, throttle)
			speed = move_toward(speed, throttle * (MAX_FORWARD_SPEED if throttle > 0 else MAX_REVERSE_SPEED), acceleration * delta)
		else:
			speed = move_toward(speed, 0.0, ROLLING_DRAG * delta)
	# A bicycle model: the front wheels define curvature, the rear axle
	# follows an arc. Convert axle displacement to the swept centre velocity.
	# Limit high-speed yaw rather than increasing steering with speed.
	var max_yaw := lerpf(1.25, DRIFT_MAX_YAW, _slide_recovery)
	var steer_limit := minf(MAX_STEER, atan(max_yaw * WHEELBASE / maxf(absf(speed), 0.1)))
	steering_angle = lerpf(steering_angle, steering * steer_limit, 1.0 - exp(-STEER_RESPONSE * delta))
	var yaw_rate := clampf(speed * tan(steering_angle) / WHEELBASE, -max_yaw, max_yaw)
	var yaw_step := yaw_rate * delta
	var old_rear := global_transform.basis.z * REAR_AXLE
	# Normal steering remains the rear-axle bicycle model. Lateral
	# momentum during a slide is handled separately in the world frame.
	lateral_speed = move_toward(lateral_speed, 0.0, absf(lateral_speed) * NORMAL_GRIP * delta + 0.03)
	var mid_forward := forward.rotated(Vector3.UP, yaw_step * 0.5)
	var mid_right := right.rotated(Vector3.UP, yaw_step * 0.5)
	rotation.y += yaw_step
	var new_rear := global_transform.basis.z * REAR_AXLE
	var horizontal := mid_forward * speed + mid_right * lateral_speed + (old_rear - new_rear) / delta
	if drifting:
		var braked := momentum.move_toward(Vector3.ZERO, HANDBRAKE_DECELERATION * delta)
		horizontal = _slide_velocity(braked, delta).limit_length(braked.length())
	elif _slide_recovery > 0.0:
		# Restore normal rear-axle grip gradually. Do not abruptly snap the
		# slide vector onto the new heading or give it an artificial boost.
		var glide := _slide_velocity(momentum + forward * (speed - previous_speed), delta)
		horizontal = horizontal.lerp(glide, _slide_recovery)
		var budget := momentum.length() + maxf(0.0, absf(speed) - absf(previous_speed))
		horizontal = horizontal.limit_length(budget)
	_last_yaw_rate = yaw_rate
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	_update_support(delta)
	move_and_slide()
	if is_on_wall():
		_last_yaw_rate = 0.0
	_update_visual(delta, (speed - previous_speed) / delta, yaw_rate * speed)


# Only the low static road surface can support a tire. The swept chassis is
# still responsible for collision with walls/vehicles, not the rays.
func _update_support(delta: float) -> void:
	var total := 0.0
	var count := 0
	for i in wheels.size():
		var wheel_at := global_transform * Vector3(wheel_rest[i].x, 0, wheel_rest[i].z)
		var query := PhysicsRayQueryParameters3D.create(wheel_at + Vector3.UP * CONTACT_RISE,
			wheel_at - Vector3.UP * CONTACT_DROP, collision_mask, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		wheel_contact[i] = not hit.is_empty() and hit.collider is StaticBody3D and hit.normal.y > 0.65
		if wheel_contact[i]:
			wheel_ground[i] = hit.position.y
			total += wheel_ground[i]
			count += 1
		else:
			wheel_ground[i] = global_position.y - SUSPENSION_TRAVEL
	if count > 0:
		var goal := total / count
		var acceleration := (goal - global_position.y) * SUSPENSION_STIFFNESS - velocity.y * SUSPENSION_DAMPING
		velocity.y = clampf(velocity.y + acceleration * delta, -8.0, 5.0)
	else:
		velocity.y -= 24.0 * delta


func has_wheel_support() -> bool:
	return wheel_contact.has(true)


func _update_visual(delta: float, acceleration: float, lateral_acceleration: float) -> void:
	var front_height := (wheel_ground[0] + wheel_ground[1]) * 0.5
	var rear_height := (wheel_ground[2] + wheel_ground[3]) * 0.5
	var left_height := (wheel_ground[0] + wheel_ground[2]) * 0.5
	var right_height := (wheel_ground[1] + wheel_ground[3]) * 0.5
	var pitch := clampf(atan2(front_height - rear_height, WHEELBASE) + acceleration * 0.004, -0.15, 0.15)
	var roll := clampf(atan2(right_height - left_height, TRACK) - lateral_acceleration * 0.012, -0.16, 0.16)
	var blend := 1.0 - exp(-10.0 * delta)
	_visual.rotation.x = lerpf(_visual.rotation.x, pitch, blend)
	_visual.rotation.z = lerpf(_visual.rotation.z, roll, blend)
	for i in wheels.size():
		# Keep the four wheel contacts independent of the visible body lean.
		var at := wheel_rest[i]
		at.y += clampf(wheel_ground[i] - global_position.y, -SUSPENSION_TRAVEL, SUSPENSION_TRAVEL)
		wheels[i].position = _visual.transform.affine_inverse() * at
		wheels[i].rotation.y = steering_angle if i < 2 else 0.0


func speed_kmh() -> int:
	return roundi(Vector2(velocity.x, velocity.z).length() * 3.6)
