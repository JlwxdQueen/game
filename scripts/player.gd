extends CharacterBody3D

signal died

const WALK_SPEED := 6.0
const RUN_SPEED := 9.0
const ACCELERATION := 32.0
const BRAKING := 32.0
const CharacterMotion = preload("res://scripts/core/character_motion.gd")
const CharacterStep = preload("res://scripts/core/character_step.gd")
const CharacterView = preload("res://scripts/presentation/character_view.gd")
const InputBindings = preload("res://scripts/core/input_bindings.gd")
const MAX_HEALTH := 100
const PistolScript = preload("res://scripts/pistol.gd")

var walk_speed := WALK_SPEED
var run_speed := RUN_SPEED
var _wait_for_neutral_input := false
var driving := false
var camera: Camera3D
# Opt in only in sessions that use screen-relative navigation.
var screen_relative_movement := false
var character_view: CharacterView
var model: Node3D:
	get: return character_view.model if character_view != null else null
var body_shape: CapsuleShape3D
var pistol: Node3D
var health := MAX_HEALTH
var dead := false
var hurt_remaining := 0.0
var body_material: StandardMaterial3D:
	get: return character_view.body_material if character_view != null else null

# Last completed movement tick, in the final facing direction.
var _local_velocity := Vector2.ZERO
var _screen_move_input := Vector2.ZERO
var _yaw_delta := 0.0


func _ready() -> void:
	name = "Player"
	build_body()
	pistol = PistolScript.new()
	add_child(pistol)
	floor_snap_length = 0.3


func build_body() -> void:
	if body_shape != null:
		return
	body_shape = CapsuleShape3D.new()
	body_shape.radius = 0.35
	body_shape.height = 1.7
	var collider := CollisionShape3D.new()
	collider.shape = body_shape
	collider.position.y = 0.85
	add_child(collider)
	character_view = CharacterView.new(self)


func add_box(size: Vector3, offset: Vector3, color: Color) -> void:
	character_view.add_box(size, offset, color)


## The replacement is visual-only; the current model pivot, capsule and
## Pistol remain attached to Player. Failed validation leaves it unchanged.
func replace_visual(visual: Node3D, tint_mesh: MeshInstance3D, surface: int = -1) -> bool:
	return character_view.replace_visual(visual, tint_mesh, surface)


func restore_default_visual() -> void:
	character_view.restore_default()


func _physics_process(delta: float) -> void:
	if dead:
		return
	hurt_remaining = maxf(0.0, hurt_remaining - delta)
	character_view.set_hurt(hurt_remaining > 0)
	if driving:
		pistol.tick(delta)
		return
	var start_position := global_position
	var start_yaw := global_rotation.y
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if _wait_for_neutral_input:
		_wait_for_neutral_input = InputBindings.movement_held()
		if _wait_for_neutral_input:
			input = Vector2.ZERO
	_screen_move_input = input
	if screen_relative_movement and camera != null:
		input = CharacterMotion.screen_to_world(input, camera.global_basis)
	var speed := run_speed if Input.is_action_pressed("sprint") else walk_speed
	var horizontal := CharacterMotion.step(Vector2(velocity.x, velocity.z), input,
		speed, ACCELERATION, BRAKING, delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.y
	if not is_on_floor():
		velocity.y -= 24.0 * delta
	else:
		velocity.y = -0.1
		var lift := CharacterStep.lift_for(self, Vector3(velocity.x, 0, velocity.z) * delta)
		if lift > 0.0:
			global_position.y += lift
	move_and_slide()
	aim_at_mouse()
	_update_motion_feedback(start_position, start_yaw, delta)
	pistol.tick(delta)


func _update_motion_feedback(start_position: Vector3, start_yaw: float, delta: float) -> void:
	if delta <= 0.0:
		reset_motion_feedback()
		return
	var displacement := global_position - start_position
	displacement.y = 0.0
	var local := displacement.rotated(Vector3.UP, -global_rotation.y) / delta
	_local_velocity = Vector2(local.x, local.z)
	_yaw_delta = angle_difference(start_yaw, global_rotation.y)


## Local +X is right, -Y (world local -Z) is forward. Speed is m/s,
## yaw_delta is the signed shortest angle in radians per physics tick.
## State and facing are live; velocity and yaw_delta describe the last tick.
func get_motion_feedback() -> Dictionary:
	var facing := -global_basis.z
	return {
		"local_velocity": _local_velocity,
		"facing": Vector2(facing.x, facing.z).normalized(),
		"yaw_delta": _yaw_delta,
		"on_floor": is_on_floor(),
		"dead": dead,
		"driving": driving,
		"hurt": hurt_remaining > 0.0,
	}


## Clear the last sample on a discontinuity (teleport/reset/vehicle transition).
## The next tick measures only its own movement, never the teleport distance.
func reset_motion_feedback() -> void:
	_screen_move_input = Vector2.ZERO
	_local_velocity = Vector2.ZERO
	_yaw_delta = 0.0


## Effective screen gesture and actual world velocity of the completed tick.
func get_screen_move_input() -> Vector2:
	return _screen_move_input


func get_world_motion_velocity() -> Vector2:
	var world := Vector3(_local_velocity.x, 0, _local_velocity.y).rotated(Vector3.UP, global_rotation.y)
	return Vector2(world.x, world.z)


func aim_at_mouse() -> void:
	if camera == null:
		return
	_aim_at_screen_position(get_viewport().get_mouse_position())


func _aim_point(mouse: Vector2) -> Variant:
	if camera == null:
		return null
	var origin := camera.project_ray_origin(mouse)
	var direction := camera.project_ray_normal(mouse)
	return Plane(Vector3.UP, global_position.y + PistolScript.SHOT_HEIGHT).intersects_ray(origin, direction)


func _aim_at_screen_position(mouse: Vector2) -> void:
	var point: Variant = _aim_point(mouse)
	if point != null:
		var target: Vector3 = point
		target.y = global_position.y
		if global_position.distance_squared_to(target) > 0.05:
			look_at(target, Vector3.UP)


func block_held_movement() -> void:
	_wait_for_neutral_input = InputBindings.movement_held()


func set_driving(value: bool) -> void:
	if value:
		pistol.cancel_reload()
	driving = value
	block_held_movement()
	visible = not value
	collision_layer = 0 if value else 1
	collision_mask = 0 if value else 1
	velocity = Vector3.ZERO
	reset_motion_feedback()


func take_damage(amount: int) -> void:
	if dead or driving or amount <= 0:
		return
	health = maxi(0, health - amount)
	hurt_remaining = 0.22
	if health == 0:
		dead = true
		velocity = Vector3.ZERO
		reset_motion_feedback()
		pistol.cancel_reload()
		pistol.visible = false
		character_view.show_death()
		died.emit()


func restore_health(value: int = MAX_HEALTH) -> void:
	health = clampi(value, 1, MAX_HEALTH)
	dead = false
	hurt_remaining = 0.0
	reset_motion_feedback()
	character_view.restore_health()
	pistol.visible = true
