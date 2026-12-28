extends RefCounted

## Local camera state, independent of input, actors, physics and UI.
enum Mode { STATIC, DYNAMIC, HYBRID }
const OFFSET := Vector3(0, 26, 18)
const FOLLOW_RATE := 7.0
const YAW_RATE := 5.0
const MAX_YAW_RATE := PI * 70.0 / 180.0
const DEADBAND := PI * 6.0 / 180.0
const CONFIRM_SECONDS := 0.18
const MAX_ANGULAR_DELTA := 0.1
const DRIVE_MAX_YAW_RATE := PI * 100.0 / 180.0
const DRIVE_ENTER := 2.0
const DRIVE_EXIT := 0.8
const CORRECTION_WEIGHT := 0.25
const CORRECTION_CAP := PI * 15.0 / 180.0
const MAX_CORRECTION_SLIP := PI * 35.0 / 180.0
const LEAD_DEFAULT_SECONDS := 0.8
const LEAD_DEFAULT_MAX := 8.0
const LEAD_DEFAULT_REVERSE := 3.0
const LEAD_SIDE_FRACTION := 0.35
const LEAD_SMOOTHING := 5.0
const LEAD_MAX_RATE := 12.0
# Exit-only transition; no walking input can affect the view.
const EXIT_YAW_RATE := PI * 30.0 / 180.0
const EXIT_YAW_SMOOTHING := 2.0
const EXIT_LEAD_SMOOTHING := 4.0
const EXIT_LEAD_RATE := 7.0

const Profile = preload("res://scripts/presentation/camera_profile.gd")
const DEFAULT_PROFILE = preload("res://resources/camera/default.tres")
var profile: Profile = DEFAULT_PROFILE.duplicate()
var mode: int = Mode.HYBRID
var _driving := false
var center := Vector3.ZERO
var yaw := 0.0
var target_yaw := 0.0
var lead_enabled := true
var lead_seconds: float:
	get: return profile.lead_seconds
var lead_max: float:
	get: return profile.lead_max
var lead_reverse_max: float:
	get: return profile.lead_reverse_max
var lead := Vector2.ZERO
var _drive_confirmed := false
var _drive_elapsed := 0.0
var _longitudinal_sign := 0
var _correction_active := false


func set_profile(value: Profile) -> void:
	profile = value.duplicate()
	profile.validate()
	hold_yaw()


func reset_reference() -> void:
	set_profile(DEFAULT_PROFILE)
	set_mode(Mode.STATIC)
	lead_enabled = false


func use_driving_preset() -> void:
	set_mode(Mode.HYBRID)
	lead_enabled = true
	configure_lead(0.8, 8.0, 3.0)


func set_actor_driving(value: bool) -> void:
	if value == _driving:
		return
	_driving = value
	hold_yaw()
	if not value:
		target_yaw = 0.0


func reset(position: Vector3, initial_yaw: float = 0.0, driving: bool = false) -> void:
	_driving = driving
	center = position
	lead = Vector2.ZERO
	yaw = wrapf(initial_yaw, -PI, PI) if driving and mode != Mode.STATIC else 0.0
	hold_yaw()


func set_mode(value: int) -> void:
	if mode == value or value < Mode.STATIC or value > Mode.HYBRID:
		return
	mode = value
	if _driving:
		hold_yaw()
	else:
		_clear_drive_history()


func mode_name() -> String:
	return ["Static", "Dynamic", "Hybrid"][mode]


func hold_yaw() -> void:
	target_yaw = yaw
	_clear_drive_history()


func _clear_drive_history() -> void:
	_drive_confirmed = false
	_drive_elapsed = 0.0
	_longitudinal_sign = 0
	_correction_active = false


func follow_position(position: Vector3, delta: float) -> void:
	if delta > 0.0:
		center = center.lerp(position, 1.0 - exp(-FOLLOW_RATE * delta))


func camera_position() -> Vector3:
	return look_target() + OFFSET.rotated(Vector3.UP, yaw)


func look_target() -> Vector3:
	return center + Vector3(lead.x, 0, lead.y)


## Fixed city orientation and centered follow. Only residual driving state
## is eased out after exit; there is no walking look-ahead or rotation input.
func advance_walk(delta: float) -> void:
	if delta <= 0.0:
		return
	set_actor_driving(false)
	var dt := minf(delta, MAX_ANGULAR_DELTA)
	target_yaw = 0.0
	_advance_yaw(dt, EXIT_YAW_RATE, EXIT_YAW_SMOOTHING)
	_advance_lead_with(Vector2.ZERO, dt, EXIT_LEAD_SMOOTHING, EXIT_LEAD_RATE)


## The real car velocity is sampled after movement/collisions. Only its
## body forward axis can determine the main heading, including in reverse.
func advance_drive(body_forward: Vector2, world_velocity: Vector2, hit_wall: bool, delta: float) -> void:
	if delta <= 0.0:
		return
	var dt := minf(delta, MAX_ANGULAR_DELTA)
	set_actor_driving(true)
	var forward := body_forward.normalized()
	var speed := world_velocity.length()
	var longitudinal := world_velocity.dot(forward)
	if hit_wall or speed < profile.drive_exit or forward.is_zero_approx():
		hold_yaw()
		_advance_lead(Vector2.ZERO, dt)
		if mode == Mode.STATIC:
			target_yaw = 0.0
			_advance_yaw(dt, deg_to_rad(profile.drive_rate), profile.drive_smoothing)
		return

	# Hysteresis around zero longitudinal speed; a sideways slide or tiny
	# change of sign cannot flip the heading or enable velocity correction.
	if longitudinal > profile.drive_exit:
		_longitudinal_sign = 1
	elif longitudinal < -profile.drive_exit:
		_longitudinal_sign = -1
	_advance_lead(_drive_lead_target(forward, world_velocity), dt)
	if mode == Mode.STATIC:
		target_yaw = 0.0
		_advance_yaw(dt, deg_to_rad(profile.drive_rate), profile.drive_smoothing)
		return
	if not _drive_confirmed:
		if speed < profile.drive_enter:
			_drive_elapsed = 0.0
			return
		_drive_elapsed += dt
		if _drive_elapsed + 0.000001 < profile.confirm:
			return
		_drive_confirmed = true

	var heading := atan2(-forward.x, -forward.y)
	var slip := forward.angle_to(world_velocity)
	# Vector2 uses a different sign convention from 3D yaw.
	var correction_active := _longitudinal_sign > 0 and longitudinal > profile.drive_exit and absf(slip) <= MAX_CORRECTION_SLIP
	var correction := -clampf(slip, -deg_to_rad(profile.correction_cap), deg_to_rad(profile.correction_cap)) * profile.correction_weight if correction_active else 0.0
	var desired := wrapf(heading + correction, -PI, PI)
	if absf(angle_difference(target_yaw, desired)) > deg_to_rad(profile.deadband) or correction_active != _correction_active:
		target_yaw = desired
	_correction_active = correction_active
	_advance_yaw(dt, deg_to_rad(profile.drive_rate), profile.drive_smoothing)


## Parameters are bounded even for callers other than the lab inspector.
func configure_lead(seconds: float, maximum: float, reverse_maximum: float) -> void:
	profile.lead_seconds = seconds
	profile.lead_max = maximum
	profile.lead_reverse_max = reverse_maximum
	profile.validate()


func _drive_lead_target(forward: Vector2, velocity: Vector2) -> Vector2:
	if not lead_enabled:
		return Vector2.ZERO
	var longitudinal := velocity.dot(forward)
	var cap := lead_reverse_max if _longitudinal_sign < 0 or longitudinal < 0.0 else lead_max
	var side := Vector2(-forward.y, forward.x)
	var lateral := clampf(velocity.dot(side) * lead_seconds, -cap * LEAD_SIDE_FRACTION, cap * LEAD_SIDE_FRACTION)
	return (forward * longitudinal * lead_seconds + side * lateral).limit_length(cap)


## Caps apply to the desired displacement. The current displacement returns
## gradually to the new cap/zero on reversal, mode toggles or parameter edits.
func _advance_lead(desired: Vector2, delta: float) -> void:
	_advance_lead_with(desired, delta, profile.lead_smoothing, profile.lead_rate)


func _advance_lead_with(desired: Vector2, delta: float, smoothing: float, rate: float) -> void:
	var step := (desired - lead) * (1.0 - exp(-smoothing * delta))
	if lead.distance_to(desired) < 0.00001 and lead.distance_to(desired) <= rate * delta:
		lead = desired
	else:
		lead += step.limit_length(rate * delta)


func _advance_yaw(delta: float, max_rate: float, smoothing: float) -> void:
	var error := angle_difference(yaw, target_yaw)
	var step := clampf(error * (1.0 - exp(-smoothing * delta)),
		-max_rate * delta, max_rate * delta)
	# Exact rest at the target, without violating the angular cap.
	if absf(error) < 0.00001 and absf(error) <= max_rate * delta:
		yaw = target_yaw
	else:
		yaw = wrapf(yaw + step, -PI, PI)
