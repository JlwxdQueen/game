extends CanvasLayer
## Session-local settings. The owning scene controls suspension and resume.
signal closed
signal changed
const Follow = preload("res://scripts/presentation/camera_follow.gd")
const Profile = preload("res://scripts/presentation/camera_profile.gd")
var follow: Follow
var panel: Control
var mode_select: OptionButton
var lead_toggle: CheckButton
var controls := {}
var active: bool:
	get: return panel != null and panel.visible

func _ready() -> void:
	layer = 20
	panel = ColorRect.new()
	panel.color = Color(0.03, 0.04, 0.05, 0.88)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	panel.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := PanelContainer.new()
	center.add_child(frame)
	var contents := VBoxContainer.new()
	frame.add_child(contents)
	var title := Label.new()
	title.text = "Настройки камеры"
	title.add_theme_font_size_override("font_size", 22)
	contents.add_child(title)
	var mode_label := Label.new()
	mode_label.text = "Режим автомобиля"
	contents.add_child(mode_label)
	mode_select = OptionButton.new()
	for name in ["Static", "Dynamic", "Hybrid"]:
		mode_select.add_item(name)
	contents.add_child(mode_select)
	mode_select.item_selected.connect(_mode_changed)
	lead_toggle = CheckButton.new()
	lead_toggle.text = "Упреждение автомобиля"
	contents.add_child(lead_toggle)
	lead_toggle.toggled.connect(_lead_changed)
	var drive_preset := Button.new()
	drive_preset.text = "Вождение: максимальный обзор (0,8 с / 8 м)"
	contents.add_child(drive_preset)
	drive_preset.pressed.connect(_drive_preset)
	var foot_label := Label.new()
	foot_label.text = "Пешком: стандартный ракурс, без упреждения"
	contents.add_child(foot_label)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(540, 340)
	contents.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	for field in Profile.FIELDS:
		var label := Label.new()
		label.text = field[1]
		grid.add_child(label)
		var number := SpinBox.new()
		number.min_value = field[3]
		number.max_value = field[4]
		number.step = field[5]
		number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(number)
		controls[field[0]] = number
		number.value_changed.connect(_number_changed.bind(field[0]))
	var buttons := HBoxContainer.new()
	contents.add_child(buttons)
	var done := Button.new()
	done.text = "Продолжить"
	buttons.add_child(done)
	done.pressed.connect(close)
	panel.hide()

func open() -> void:
	_sync()
	panel.show()
	mode_select.grab_focus()

func close() -> void:
	if not active:
		return
	panel.hide()
	closed.emit()

func _input(event: InputEvent) -> void:
	if active and (event.is_action_pressed("camera_settings", false, true) or event.is_action_pressed("pause_game")) and not event.is_echo():
		get_viewport().set_input_as_handled()
		close()

func _mode_changed(value: int) -> void:
	follow.set_mode(value)
	changed.emit()

func _lead_changed(value: bool) -> void:
	follow.lead_enabled = value
	changed.emit()

func _drive_preset() -> void:
	follow.use_driving_preset()
	_sync()
	changed.emit()

func _number_changed(value: float, key: String) -> void:
	follow.profile.set(key, value)
	follow.profile.validate()
	if follow._driving:
		follow.hold_yaw()
	_sync()
	changed.emit()

func _sync() -> void:
	mode_select.select(follow.mode)
	lead_toggle.set_pressed_no_signal(follow.lead_enabled)
	for key in controls:
		controls[key].set_value_no_signal(follow.profile.get(key))
