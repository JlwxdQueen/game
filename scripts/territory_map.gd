extends Control

const TerritoryScript = preload("res://scripts/territories.gd")
const Layout = preload("res://scripts/district_layout.gd")

var world: Node3D
var title: Label
var details: Label
var message: Label
var confirm_button: Button
var clear_button: Button
var map_canvas: Control
var buttons: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color(0.025, 0.04, 0.06, 0.96)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("17232d")
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	title = add_label(column, 24)
	var legend := add_label(column, 16)
	legend.text = "Зелёный — свои · красный — шпана · жёлтая рамка — выбор"
	map_canvas = Control.new()
	map_canvas.custom_minimum_size = Vector2(720, 320)
	map_canvas.draw.connect(draw_roads)
	column.add_child(map_canvas)
	for id: String in ["home", "yards", "docks"]:
		var button := Button.new()
		var rect: Rect2 = Layout.DISTRICT_RECTS[id]
		button.position = Vector2(20, 10) + (rect.position - Layout.BOUNDS.position) / Layout.BOUNDS.size * Vector2(680, 300)
		button.size = rect.size / Layout.BOUNDS.size * Vector2(680, 300)
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 17)
		button.pressed.connect(select_district.bind(id))
		map_canvas.add_child(button)
		buttons[id] = button
	details = add_label(column, 17)
	message = add_label(column, 16)
	confirm_button = add_button(column, "", world.confirm_map_selection)
	clear_button = add_button(column, "Убрать захват из плана", world.clear_capture_plan)
	add_button(column, "M / Esc — назад", world.close_map)
	visible = false


func add_label(parent: Node, font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func add_button(parent: Node, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 38
	button.add_theme_font_size_override("font_size", 17)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func select_district(id: String) -> void:
	world.territories.selected_id = id
	world.territories.message = ""


func draw_roads() -> void:
	for road: Rect2 in Layout.ROADS:
		var at := Vector2(20, 10) + (road.position - Layout.BOUNDS.position) / Layout.BOUNDS.size * Vector2(680, 300)
		map_canvas.draw_rect(Rect2(at, road.size / Layout.BOUNDS.size * Vector2(680, 300)), Color("738998"))


func _process(_delta: float) -> void:
	if not visible:
		return
	var territories: Node = world.territories
	var planning: bool = world.economy.phase == world.economy.Phase.PLANNING
	var operations: bool = world.economy.phase == world.economy.Phase.OPERATIONS
	title.text = "КВАРТАЛЫ · ХОД %d · КРЫШЕВАНИЕ $%d / ХОД" % [world.economy.turn, territories.racket_income()]
	var ids := ["home", "yards", "docks"]
	for index in ids.size():
		var id: String = ids[index]
		var own: bool = territories.owners[id] == TerritoryScript.PLAYER
		var status := "свой" if own else ("доступен для захвата" if territories.can_capture(id) else "нет общей границы")
		var button: Button = buttons[id]
		button.text = "%d · %s\n%s\nКрышевание: $%d / ход" % [index + 1, territories.title_of(id), status, TerritoryScript.DISTRICTS[id].income]
		var style := StyleBoxFlat.new()
		style.bg_color = Color("244a3c") if own else Color("552d35")
		style.border_color = Color("f4cd32") if territories.selected_id == id else Color("65808b")
		style.set_border_width_all(3 if territories.selected_id == id else 1)
		button.add_theme_stylebox_override("normal", style)
		button.add_theme_stylebox_override("hover", style)
		button.add_theme_stylebox_override("pressed", style)
	var selected: String = territories.selected_id
	details.text = "Выбрано: %s · план: %s\n1/2/3 — выбрать квартал · Enter — подтвердить\nСхема тестовой зоны: захватывать можно только соседние чужие кварталы." % [territories.title_of(selected), territories.title_of(territories.planned_id)]
	message.text = territories.message
	message.visible = not message.text.is_empty()
	confirm_button.text = "Enter — запланировать захват" if planning else "Enter — начать захват"
	confirm_button.disabled = not territories.can_capture(selected) or not (planning or operations)
	if operations and (not world.missions.active_id.is_empty() or world.missions.states.capture != world.missions.State.AVAILABLE):
		confirm_button.disabled = true
		message.text = "Сначала заверши активную операцию; один захват за ход."
		message.visible = true
	if operations and world.police.active():
		confirm_button.disabled = true
		message.text = "Сначала уйди от полиции."
		message.visible = true
	clear_button.visible = planning and not territories.planned_id.is_empty()
