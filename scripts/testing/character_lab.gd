extends Node3D

const InputBindings = preload("res://scripts/core/input_bindings.gd")
const CityEnvironment = preload("res://scripts/presentation/city_environment.gd")
const Primitive = preload("res://scripts/presentation/primitive_factory.gd")
const Player = preload("res://scripts/player.gd")

const Car = preload("res://scripts/car.gd")
const VehicleTransfer = preload("res://scripts/core/vehicle_transfer.gd")

const CameraFollow = preload("res://scripts/presentation/camera_follow.gd")
const CameraSettings = preload("res://scripts/presentation/camera_settings.gd")
const STOP_SPEED := 0.05

@export_enum("Static", "Dynamic", "Hybrid") var camera_mode: int = 2
@export var look_ahead_enabled := true
@export_range(0.0, 0.8, 0.05) var look_ahead_seconds := 0.8
@export_range(0.0, 8.0, 0.25) var look_ahead_max := 8.0
@export_range(0.0, 8.0, 0.25) var look_ahead_reverse_max := 3.0

@onready var camera: Camera3D = $Camera3D
@onready var start: Marker3D = $Start
@onready var car_start: Marker3D = $CarStart
@onready var status: Label = $HUD/Status

var player := Player.new()
var car := Car.new()
var alternate_profile := false
var paused := false
var notice := ""
var speed := 0.0
var stop_time := 0.0
var measuring_stop := false
var had_move_input := false
var camera_follow := CameraFollow.new()
var camera_settings: CameraSettings
var camera_target: Vector3:
	get:
		return camera_follow.center


func _ready() -> void:
	InputBindings.configure()
	CityEnvironment.build(self)
	add_child(player)
	preload("res://scripts/presentation/hero_visual.gd").install(player)
	add_child(car)
	var shadows := preload("res://scripts/contact_shadows.gd").new()
	add_child(shadows)
	shadows.follow(player, Vector2(0.95, 0.85), 0.32)
	shadows.follow(car, Vector2(2.6, 6.2), 0.42)
	for distance in range(0, 13, 2):
		Primitive.block(self, "DistanceTick", Vector3(0.6, 0.008, 0.06),
			Vector3(-1.5, 0.006, start.position.z - distance), Color("aaa99a"), false)
	# Physical positive control beside the existing decorative curb and wheel stop.
	Primitive.block(self, "LowStep", Vector3(2.4, 0.12, 1.5), Vector3(4.5, 0.06, 4), Color("888176"))
	for spot in [$YardSpotWest, $YardSpotEast]:
		Primitive.block(spot, "Mark", Vector3(0.65, 0.008, 0.2),
			Vector3(0, 0.006, 0), Color("aaa99a"), false)
	player.camera = camera
	player.screen_relative_movement = true
	camera_follow.set_mode(camera_mode)
	_apply_lead_settings()
	camera_settings = CameraSettings.new()
	camera_settings.follow = camera_follow
	add_child(camera_settings)
	camera_settings.closed.connect(_close_camera_settings)
	camera_settings.changed.connect(_sync_camera_settings)
	_reset_player()


func _physics_process(delta: float) -> void:
	if paused:
		return
	# Apply yaw after the Player tick: input and aim used the same camera.
	var before := camera_follow.yaw
	var lead_before := camera_follow.lead
	if car.occupied:
		var forward := -car.global_basis.z
		var actual := car.get_real_velocity()
		camera_follow.advance_drive(Vector2(forward.x, forward.z), Vector2(actual.x, actual.z),
			car.is_on_wall(), delta)
	else:
		camera_follow.advance_walk(delta)
	if camera_follow.yaw != before or camera_follow.lead != lead_before:
		_position_camera()
	if car.occupied:
		_update_status()
		return
	# Player has already called move_and_slide() at the default physics priority.
	var local_velocity: Vector2 = player.get_motion_feedback().local_velocity
	var previous_speed := speed
	speed = local_velocity.length()
	var moving := not Input.get_vector("move_left", "move_right", "move_forward", "move_back").is_zero_approx()
	if had_move_input and not moving:
		stop_time = 0.0
		measuring_stop = previous_speed > STOP_SPEED
	if moving:
		measuring_stop = false
	if measuring_stop:
		stop_time += delta
		measuring_stop = speed > STOP_SPEED
	had_move_input = moving
	_update_status()


func _process(delta: float) -> void:
	if paused:
		return
	var target := car.global_position if car.occupied else player.global_position
	camera_follow.follow_position(target, delta)
	_position_camera()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if camera_settings.active:
		if event.is_action_pressed("camera_settings", false, true) or event.is_action_pressed("pause_game"):
			camera_settings.close()
		return
	if event.is_action_pressed("reset"):
		_reset_player()
	elif event.is_action_pressed("pause_game"):
		_set_paused(not paused)
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_TAB:
		alternate_profile = not alternate_profile
		_reset_player()
	elif not paused and event.is_action_pressed("camera_settings", false, true):
		camera_settings.open()
		_set_paused(true)
	elif not paused and event.is_action_pressed("camera_mode", false, true):
		camera_mode = (camera_mode + 1) % 3
		camera_follow.set_mode(camera_mode)
		_update_status()
	elif not paused and event.is_action_pressed("camera_lead", false, true):
		look_ahead_enabled = not look_ahead_enabled
		_apply_lead_settings()
		_update_status()
	elif not paused and (event.is_action_pressed("camera_less_lead", false, true) or event.is_action_pressed("camera_more_lead", false, true)):
		look_ahead_seconds += 0.05 if event.is_action_pressed("camera_more_lead", false, true) else -0.05
		_apply_lead_settings()
		_update_status()
	elif not paused and event.is_action_pressed("interact"):
		_interact()


func _close_camera_settings() -> void:
	_set_paused(false)


func _sync_camera_settings() -> void:
	camera_mode = camera_follow.mode
	look_ahead_enabled = camera_follow.lead_enabled
	look_ahead_seconds = camera_follow.lead_seconds
	look_ahead_max = camera_follow.lead_max
	look_ahead_reverse_max = camera_follow.lead_reverse_max
	_update_status()


func _apply_lead_settings() -> void:
	camera_follow.lead_enabled = look_ahead_enabled
	camera_follow.configure_lead(look_ahead_seconds, look_ahead_max, look_ahead_reverse_max)
	look_ahead_seconds = camera_follow.lead_seconds
	look_ahead_max = camera_follow.lead_max
	look_ahead_reverse_max = camera_follow.lead_reverse_max


func _interact() -> void:
	if car.occupied:
		match VehicleTransfer.try_exit(player, car):
			VehicleTransfer.ExitResult.EXITED:
				camera_follow.set_actor_driving(false)
				notice = "Пешком · отпусти WASD для продолжения"
			VehicleTransfer.ExitResult.TOO_FAST:
				notice = "Сначала останови машину"
			VehicleTransfer.ExitResult.NO_SPACE:
				notice = "Нет места для выхода — отъедь от препятствия"
	elif VehicleTransfer.try_enter(player, car):
		camera_follow.set_actor_driving(true)
		notice = "За рулём · отпусти WASD для продолжения"
		_reset_measurement()
	else:
		notice = "Подойди ближе к машине"
	_update_status()


func _set_paused(value: bool) -> void:
	paused = value
	player.set_physics_process(not value)
	car.set_physics_process(not value)
	if not value:
		player.block_held_movement()
		car.block_held_movement()
	_update_status()


func _reset_player() -> void:
	player.walk_speed = 3.2 if alternate_profile else Player.WALK_SPEED
	player.run_speed = 6.0 if alternate_profile else Player.RUN_SPEED
	car.occupied = false
	car.global_transform = car_start.global_transform
	car.reset_motion()
	car.reset_physics_interpolation()
	player.set_driving(false)
	player.global_transform = start.global_transform
	player.velocity = Vector3.ZERO
	player.restore_health()
	player.reset_physics_interpolation()
	notice = ""
	_set_paused(false)
	_reset_measurement()
	camera_follow.reset(player.global_position)
	_position_camera()
	camera.reset_physics_interpolation()
	_update_status()


func _reset_measurement() -> void:
	speed = 0.0
	stop_time = 0.0
	measuring_stop = false
	had_move_input = false


func _position_camera() -> void:
	camera.global_position = camera_follow.camera_position()
	camera.look_at(camera_follow.look_target(), Vector3.UP)


func _update_status() -> void:
	var motion := player.get_motion_feedback()
	var local_velocity: Vector2 = motion.local_velocity
	var profile := "B · 3.2 / 6" if alternate_profile else "A · 6 / 9"
	var lead_label := "Вкл" if camera_follow.lead_enabled else "Выкл"
	var mode := "Пауза" if paused else ("За рулём · %d км/ч" % car.speed_kmh() if car.occupied else "Пешком")
	status.text = ("Двор · %s · Профиль %s м/с · %s (%.0f°)\n" +
		"Пешком: стандартный ракурс, без упреждения\n" +
		"WASD · Shift — бег · E — машина · Space — дрифт\n" +
		"C — камера · H — упреждение · -/= — время · K — настройки · Tab — профиль\n" +
		"Lead: %s · %.2f с · %.2f м · Backspace — сброс · Esc — пауза\n" +
		"Пешком: %.2f м/с · Остановка: %.2f с\n" +
		"Вправо: %+.2f · Вперёд: %+.2f м/с · Поворот: %+.1f°/тик\n%s") % [
		mode, profile, camera_follow.mode_name(), rad_to_deg(camera_follow.yaw), lead_label, camera_follow.lead_seconds, camera_follow.lead.length(), speed, stop_time, local_velocity.x, -local_velocity.y, rad_to_deg(motion.yaw_delta), notice]
