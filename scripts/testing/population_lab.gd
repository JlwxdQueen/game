extends "res://scripts/presentation/city_demo.gd"

const Port = preload("res://scripts/ambient/port_population.gd")
const Population = preload("res://scripts/ambient/ambient_population.gd")

var population: Population


func _ready() -> void:
	focus = Layout.DOCKS
	super()
	for label in find_children("*", "Label", true, false):
		label.text = "ПОРТ · WASD — камера · Shift — быстрее · 4 — перекрёсток"
	population = Port.attach(self, Port.profile(), {"camera": camera})
	population.set_enabled(true)
	var intro := create_tween()
	intro.tween_interval(0.7)
	intro.tween_property(self, "focus", Port.CENTER, 1.2).set_trans(Tween.TRANS_SINE)


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_4:
		focus = Port.CENTER
		update_view()
