extends "res://scripts/presentation/city_demo.gd"

const Port = preload("res://scripts/ambient/port_population.gd")
const Population = preload("res://scripts/ambient/ambient_population.gd")

var population := Population.new()


func _ready() -> void:
	focus = Layout.DOCKS
	super()
	for label in find_children("*", "Label", true, false):
		label.text = "ПОРТ · WASD — камера · Shift — быстрее · 4 — перекрёсток"
	add_child(population)
	population.configure(Port.routes(), Port.profile(), {"camera": camera,
		"protected": [Layout.PLAYER_SPAWN, Layout.CAR_SPAWN, Layout.HOME, Layout.TARGET,
			Layout.YARDS, Layout.DOCKS, Layout.SUPPLIER, Layout.ROUTE_DEFENSE]})
	population.set_enabled(true)
	var intro := create_tween()
	intro.tween_interval(0.7)
	intro.tween_property(self, "focus", Port.CENTER, 1.2).set_trans(Tween.TRANS_SINE)


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_4:
		focus = Port.CENTER
		update_view()
