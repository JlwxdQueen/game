extends Node3D

# Art-only composition: no World session, economy, missions, player or police.
const Layout = preload("res://scripts/district_layout.gd")
var camera: Camera3D
var focus := Layout.PLAYER_SPAWN
func _ready() -> void:
	preload("res://scripts/presentation/city_environment.gd").build(self)
	preload("res://scripts/district_builder.gd").new().build(self)
	camera = Camera3D.new()
	camera.fov = 49.0
	camera.far = 250.0
	add_child(camera)
	camera.current = true
	update_view()
	var layer := CanvasLayer.new()
	add_child(layer)
	var label := Label.new()
	label.position = Vector2(22,18)
	label.text = "ДЕМО КВАРТАЛА · WASD — камера · Shift — быстрее · 1/2/3 — ракурсы"
	layer.add_child(label)
func block(title: String, size: Vector3, at: Vector3, color: Color, solid: bool = true) -> Node3D:
	return preload("res://scripts/presentation/primitive_factory.gd").block(self,title,size,at,color,solid)
func update_view() -> void:
	camera.position = focus + Vector3(0,26,18)
	camera.look_at(focus)
func _process(delta: float) -> void:
	var move := Vector3(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),0,float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
	focus += move * (32.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 12.0) * delta
	update_view()
func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_1: focus = Layout.PLAYER_SPAWN
		KEY_2: focus = Vector3(-48,0,24)
		KEY_3: focus = Vector3(-32,0,62)
	update_view()
