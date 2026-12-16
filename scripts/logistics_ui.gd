extends Control

const LogisticsScript = preload("res://scripts/logistics.gd")
var world: Node3D
var title: Label
var summary: Label
var warning: Label
var message: Label
var route_buttons: Dictionary = {}
var guard_labels: Dictionary = {}
var minus_buttons: Dictionary = {}
var plus_buttons: Dictionary = {}
var hire_button: Button
var repair_button: Button
var defense_button: Button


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
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 24)
	column.add_child(body)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	body.add_child(left)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	body.add_child(right)
	add_label(left, 18).text = "Поставщик в порту → домашняя точка"
	for id: String in ["safe", "short"]:
		route_buttons[id] = add_button(left, "", world.choose_supply_route.bind(id))
	summary = add_label(left, 17)
	add_label(right, 18).text = "Распределение бойцов"
	for id: String in ["route", "home", "yards", "docks"]:
		var row := HBoxContainer.new()
		right.add_child(row)
		var label := add_label(row, 17)
		label.custom_minimum_size.x = 225
		guard_labels[id] = label
		minus_buttons[id] = add_button(row, "−", world.adjust_guard.bind(id, -1))
		plus_buttons[id] = add_button(row, "+", world.adjust_guard.bind(id, 1))
	hire_button = add_button(right, "Нанять бойца: $100", world.hire_guard)
	repair_button = add_button(left, "Открыть новую точку: $250", world.reopen_business)
	warning = add_label(column, 18)
	message = add_label(column, 16)
	defense_button = add_button(column, "3 — начать личную защиту", world.start_defense)
	add_button(column, "L / Esc — назад", world.close_logistics)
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
	button.custom_minimum_size.y = 36
	button.add_theme_font_size_override("font_size", 17)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _process(_delta: float) -> void:
	if not visible:
		return
	var supply: Node = world.logistics
	var planning: bool = supply.planning_allowed()
	title.text = "ПОСТАВКИ И ОХРАНА · ХОД %d · БОЙЦЫ %d / %d · РЕЗЕРВ %d" % [world.economy.turn, supply.crew, supply.MAX_CREW, supply.reserve()]
	for id: String in route_buttons:
		route_buttons[id].text = ("✓ " if supply.route_id == id else "") + LogisticsScript.ROUTES[id].title + " · $%d / ход" % LogisticsScript.ROUTES[id].cost
		route_buttons[id].disabled = not planning
	var status := "работает" if supply.business_active else "разорена — нужно восстановление"
	if supply.supply_lost:
		status = "поставка потеряна в этом ходу"
	summary.text = "Точка: %s\nМаршрут: %s\nСодержание банды: $%d / ход\nКороткий путь: %s\n\nНазначения меняются в планировании.\nЛичная доставка (1) остаётся отдельной\nоперацией за дополнительную прибыль." % [status, "через чужой квартал" if supply.route_is_hostile() else "обходит чужие кварталы", supply.crew_cost(), "опасен" if supply.route_is_hostile() else ("опасен, пока складской чужой" if supply.route_id == "safe" else "безопасен после захвата")]
	for id: String in guard_labels:
		var own: bool = id == "route" or world.territories.owners[id] == world.territories.PLAYER
		var name: String = "Маршрут" if id == "route" else world.territories.title_of(id)
		guard_labels[id].text = "%s: %d%s" % [name, supply.guards[id], "" if own else " (чужой)"]
		minus_buttons[id].disabled = not planning or supply.guards[id] == 0
		plus_buttons[id].disabled = not planning or not own or supply.reserve() == 0
	hire_button.disabled = not planning or supply.crew >= supply.MAX_CREW or world.economy.cash < supply.HIRE_COST
	repair_button.visible = not supply.business_active
	repair_button.disabled = not planning or world.economy.cash < supply.REOPEN_COST
	warning.text = supply.attack_text()
	message.text = supply.message
	message.visible = not message.text.is_empty()
	defense_button.visible = supply.is_pending()
	defense_button.disabled = not world.missions.active_id.is_empty() or world.economy.phase != world.economy.Phase.OPERATIONS
