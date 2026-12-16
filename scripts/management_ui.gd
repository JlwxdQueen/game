extends Control

const EconomyScript = preload("res://scripts/economy.gd")

var world: Node3D
var title: Label
var balance: Label
var details: Label
var conditions: Label
var message: Label
var upgrade_button: Button
var start_button: Button
var end_button: Button
var next_button: Button
var back_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color(0.025, 0.04, 0.06, 0.94)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 620
	var style := StyleBoxFlat.new()
	style.bg_color = Color("17232d")
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 22
	style.content_margin_bottom = 22
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	title = add_label(column, 25, Color("f4cd32"))
	balance = add_label(column, 21, Color("d6edca"))
	details = add_label(column, 18)
	conditions = add_label(column, 16, Color("b9c9d6"))
	message = add_label(column, 16, Color("ffda9d"))
	add_button(column, "M — карта кварталов и захват", world.open_map)
	add_button(column, "L — поставки, бойцы и предупреждение об атаке", world.open_logistics)
	upgrade_button = add_button(column, "", world.upgrade_business)
	start_button = add_button(column, "Enter — начать выезды", world.begin_turn)
	end_button = add_button(column, "N — завершить ход и получить доход", world.end_turn)
	next_button = add_button(column, "Enter — следующий ход", world.next_turn)
	back_button = add_button(column, "B / Esc — вернуться в город", world.close_management)


func add_label(parent: Node, font_size: int, color: Color = Color("edf0ef")) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func add_button(parent: Node, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	# Keyboard shortcuts are handled by the world; Enter must not accidentally
	# repeat the last button clicked with the mouse (for example, an upgrade).
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 40
	button.add_theme_font_size_override("font_size", 18)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _process(_delta: float) -> void:
	if not visible:
		return
	var economy: Node = world.economy
	var planning: bool = economy.phase == EconomyScript.Phase.PLANNING
	var operations: bool = economy.phase == EconomyScript.Phase.OPERATIONS
	var results: bool = economy.phase == EconomyScript.Phase.RESULTS
	var data: Dictionary = economy.last_statement if results else economy.forecast()
	title.text = "ХОД %d · %s" % [economy.turn, "ИТОГИ" if results else ("ПЛАНИРОВАНИЕ" if planning else "БИЗНЕС")]
	balance.text = "Деньги: $%d   ·   Домашняя точка: уровень %d / 3" % [economy.cash, economy.business_level]
	details.text = "Доход точки: +$%d\nКрышевание кварталов: +$%d\nРабота точки: −$%d\nАвтоматические поставки: −$%d\nБанда, лечение и боезапас: −$%d\nБонусы операций: +$%d\nПотери операций: −$%d\n\n%s: %s$%d\nРазвитие и найм: $%d (уже оплачены)" % [data.revenue, data.territory_income, data.business_cost, data.transport_cost, data.crew_cost, data.mission_bonus, data.mission_losses, "Итог хода" if results else "Прогноз по текущим результатам", "+" if data.net >= 0 else "−", absi(data.net), data.investments]
	if results:
		details.text += "\nБаланс: $%d − $%d %s $%d = $%d" % [data.opening_cash, data.investments, "+" if data.net >= 0 else "−", absi(data.net), data.closing_cash]
	conditions.text = "Улучшение повышает обычный доход. Миссии дают отдельный результат.\nПосле выездов: минимум одна операция с успехом или провалом.\nНачало нового хода возвращает героя и машину на старт."
	if planning:
		conditions.text = "План захвата: %s\n%s" % [world.territories.title_of(world.territories.planned_id), world.logistics.attack_text()]
		if not world.logistics.business_active:
			conditions.text += "\nТочка разорена: восстановление за $250 в L."
	if operations:
		conditions.text = economy.end_blocker()
		if conditions.text.is_empty():
			conditions.text = "Можно завершить ход или вернуться в город и продолжить играть."
	elif results:
		conditions.text = "Расчёт выполнен один раз. Следующий ход начнётся с планирования."
	message.text = economy.message
	message.visible = not message.text.is_empty()
	upgrade_button.visible = planning
	upgrade_button.disabled = economy.business_level >= economy.MAX_LEVEL or economy.cash < economy.upgrade_cost() or not world.logistics.business_active
	upgrade_button.text = "Максимальный уровень точки" if economy.business_level >= economy.MAX_LEVEL else "U — улучшить точку за $%d" % economy.upgrade_cost()
	start_button.visible = planning
	end_button.visible = operations
	end_button.disabled = not economy.end_blocker().is_empty()
	next_button.visible = results
	back_button.visible = operations
