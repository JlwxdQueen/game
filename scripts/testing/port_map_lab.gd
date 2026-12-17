extends Node3D

const START := Vector3(24, 0.1, 36)
var car := preload("res://scripts/car.gd").new()
var camera := Camera3D.new()


func _ready() -> void:
	preload("res://scripts/core/input_bindings.gd").configure()
	preload("res://scripts/presentation/city_environment.gd").build(self)
	add_child(car)
	car.occupied = true
	add_child(camera)
	camera.fov = 49
	camera.current = true
	_reset_car()
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var hint := Label.new()
	hint.position = Vector2(22, 18)
	hint.text = "Домашний двор   ·   WASD — езда   ·   Пробел — ручник   ·   Backspace — сброс"
	hint.add_theme_constant_override("outline_size", 5)
	canvas.add_child(hint)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("reset"):
		_reset_car()


func _reset_car() -> void:
	car.transform = Transform3D(Basis.IDENTITY, START)
	car.velocity = Vector3.ZERO
	car.steering_angle = 0.0
	for wheel in car.front_wheels:
		wheel.rotation.y = 0.0
	car.reset_physics_interpolation()
	_follow()


func _process(_delta: float) -> void:
	_follow()


func _follow() -> void:
	camera.position = car.position + Vector3(0, 26, 18)
	camera.look_at(car.position)
