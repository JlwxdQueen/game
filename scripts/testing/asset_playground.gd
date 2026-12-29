extends Node3D
## Runtime catalogue layout, no generated files or gameplay session.
const Library = preload("res://scripts/toolkit/asset_library.gd")
const Factory = preload("res://scripts/toolkit/asset_factory.gd")
const Stage = preload("res://scripts/toolkit/showcase_stage.gd")
const Roads = preload("res://scripts/toolkit/road_builder.gd")
const Materials = preload("res://scripts/city_materials.gd")
const Inspection = preload("res://scripts/toolkit/showcase_inspection.gd")
const GAP := 6.0
const WIDTH := 100.0
const ZONES := {
	"buildings": "Жилые здания", "commercial": "Коммерческие здания и витрины",
	"warehouses": "Промышленные здания", "architecture": "Архитектурные элементы",
	"roof": "Крыши и оборудование", "roads": "Дороги и разметка",
	"sidewalk": "Тротуары и бордюры", "street": "Уличная мебель",
	"vehicles": "Автомобили", "vegetation": "Растительность",
	"fences": "Заборы и ограждения", "yards": "Дворовые объекты",
	"industrial": "Промышленные объекты", "port": "Портовые объекты",
	"signage": "Вывески", "decals": "Декали", "materials": "Материалы",
	"characters": "Персонажи"
}

var library := Library.new()
var exhibits: Dictionary = {}
var zones: Dictionary = {}
var player: CharacterBody3D
var camera := Camera3D.new()
var category_picker := OptionButton.new()
var asset_picker := OptionButton.new()
var status := Label.new()
var zoom := 1.0
var yaw := 0.0
var ground_area := Rect2()
var ready_ok := false


static func zone_for(entry: Dictionary) -> String:
	var zone: String = entry.category
	if zone == "buildings":
		if "industrial" in entry.zones:
			return "warehouses"
		if entry.id in ["corner_deli", "cream_retail", "red_corner", "terrace_barber"]:
			return "commercial"
	if zone == "architecture":
		if "roof" in entry.zones:
			return "roof"
		if entry.get("recipe") == "storefront":
			return "commercial"
		if entry.get("recipe") == "yard":
			return "yards" if entry.id in ["garage", "tool_shed"] else "fences"
	if zone == "roads" and "sidewalk" in entry.zones:
		return "sidewalk"
	return zone


func _ready() -> void:
	library.scan()
	if not library.errors.is_empty():
		_fail(str(library.errors))
		return
	preload("res://scripts/core/input_bindings.gd").configure()
	preload("res://scripts/presentation/city_environment.gd").build(self)
	if not _build_exhibits():
		return
	player = preload("res://scripts/player.gd").new()
	add_child(player)
	player.camera = camera
	player.pistol.hide()
	var shadows := preload("res://scripts/contact_shadows.gd").new()
	add_child(shadows)
	shadows.follow(player, Vector2(0.95, 0.85), 0.32)
	add_child(camera)
	camera.current = true
	camera.fov = Stage.CAMERA_FOV
	camera.far = Stage.CAMERA_FAR
	_build_hud()
	_jump_to(exhibits.keys()[0])
	ready_ok = true
	print("PLAYTEST_ASSETS_READY ", exhibits.size(), " assets, ", zones.size(), " zones")


func _fail(message: String) -> void:
	push_error("Asset Playground: " + message)
	get_tree().quit(1)


func _build_exhibits() -> bool:
	var groups := {}
	for entry in library.list_assets():
		var key := zone_for(entry)
		if not groups.has(key):
			groups[key] = []
		groups[key].append(entry)
	var z := 0.0
	var max_x := WIDTH
	for key in ZONES:
		if not groups.has(key):
			continue
		var ids: Array = []
		var x := 0.0
		var row_depth := 0.0
		for entry in groups[key]:
			var issues := Inspection.metadata(entry)
			if not issues.errors.is_empty():
				_fail(entry.id + ": " + str(issues.errors))
				return false
			var root := Node3D.new()
			root.name = str(entry.id)
			root.set_meta("asset_id", entry.id)
			add_child(root)
			_create_sample(root, entry)
			var box := Stage.visible_bounds(root)
			if box.size == Vector3.ZERO or not box.is_finite():
				_fail("Missing geometry: " + entry.id)
				return false
			var size := Vector2(maxf(box.size.x, float(entry.size[0])), maxf(box.size.z, float(entry.size[2])))
			size = size.max(Vector2(2, 2))
			if x > 0 and x + size.x > WIDTH:
				z += row_depth + GAP
				x = 0.0
				row_depth = 0.0
			var rect := Rect2(Vector2(x, z), size)
			var center := rect.get_center()
			root.position = Vector3(center.x - box.get_center().x, 0, center.y - box.get_center().z)
			if entry.category in ["roads", "vehicles", "decals"] and entry.kind != "road":
				var surface := "concrete" if "concrete" in entry.materials else "asphalt"
				Roads.box(self, "SampleSurface", rect.grow(0.5), -0.035, 0.075, surface, Color.WHITE)
			var spawn := Vector3(center.x, 0.1, rect.end.y + 2.5)
			_sign(entry.id, Vector3(center.x, 1.0, rect.end.y + 0.65), 0.018)
			exhibits[entry.id] = {"root":root, "rect":rect, "spawn":spawn, "zone":key}
			ids.append(entry.id)
			x += size.x + GAP
			row_depth = maxf(row_depth, size.y)
			max_x = maxf(max_x, rect.end.x)
		zones[key] = ids
		var first: Dictionary = exhibits[ids[0]]
		_sign(ZONES[key], Vector3(-5, 2.8, first.rect.get_center().y), 0.035)
		z += row_depth + GAP * 2
	if exhibits.size() != library.entries.size() or exhibits.is_empty():
		_fail("Catalogue coverage mismatch")
		return false
	ground_area = Rect2(-12, -12, max_x + 24, z + 24)
	Roads.box(self, "Ground", ground_area, -0.2, 0.4, "concrete", Color.WHITE, true)
	return true


func _create_sample(root: Node3D, entry: Dictionary) -> void:
	match entry.kind:
		"road":
			var half := float(entry.size[2]) / 2
			var network := Roads.plan([{"id":entry.id, "template":entry.id, "points":[[0, -half], [0, half]]}])
			Roads.build(root, network)
		"material":
			Roads.box(root, "MaterialSample", Rect2(-1, -1, 2, 2), 0.5, 1.0, entry.material, Color.WHITE, true)
		_:
			Factory.create(root, entry)


func _sign(title: String, at: Vector3, pixel_size: float) -> void:
	var sign := Label3D.new()
	sign.text = title
	sign.position = at
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.pixel_size = pixel_size
	sign.font_size = 34
	sign.outline_size = 8
	add_child(sign)


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 16)
	canvas.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	var hint := Label.new()
	hint.text = "Asset Playground · WASD / стрелки · Shift — бег\nO/P или колесо — масштаб · Q/E — поворот камеры · Esc — выход"
	column.add_child(hint)
	for key in zones:
		category_picker.add_item(ZONES[key])
	category_picker.focus_mode = Control.FOCUS_NONE
	column.add_child(category_picker)
	asset_picker.focus_mode = Control.FOCUS_NONE
	column.add_child(asset_picker)
	status.text = ""
	column.add_child(status)
	category_picker.item_selected.connect(_select_zone)
	asset_picker.item_selected.connect(_select_asset)
	_select_zone(0)


func _select_zone(index: int) -> void:
	var key: String = zones.keys()[index]
	asset_picker.clear()
	for id in zones[key]:
		asset_picker.add_item(id)
	asset_picker.select(0)
	_select_asset(0)


func _select_asset(index: int) -> void:
	_jump_to(asset_picker.get_item_text(index))


func _jump_to(id: String) -> void:
	player.global_position = exhibits[id].spawn
	player.velocity = Vector3.ZERO
	player.reset_motion_feedback()
	player.reset_physics_interpolation()
	_follow()


func _follow() -> void:
	var target := player.global_position
	camera.global_position = target + Stage.GAME_OFFSET.rotated(Vector3.UP, yaw) * zoom
	camera.look_at(target, Vector3.UP)


func _process(_delta: float) -> void:
	if not ready_ok:
		return
	if not ground_area.has_point(Vector2(player.position.x, player.position.z)) or player.position.y < -2:
		_jump_to(asset_picker.get_item_text(asset_picker.selected))
	_follow()
	var nearest := ""
	var distance := INF
	var point := Vector2(player.position.x, player.position.z)
	for id in exhibits:
		var rect: Rect2 = exhibits[id].rect
		var d := point.distance_squared_to(point.clamp(rect.position, rect.end))
		if d < distance:
			distance = d
			nearest = id
	status.text = "%s · %s\n%d объектов · %d зон" % [ZONES[exhibits[nearest].zone], nearest, exhibits.size(), zones.size()]


func _zoom_by(factor: float) -> void:
	zoom = clampf(zoom * factor, 0.22, 1.8)


func _unhandled_input(event: InputEvent) -> void:
	if not ready_ok:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_by(0.8)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_by(1.0 / 0.8)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_Q: yaw -= PI / 4
			KEY_E: yaw += PI / 4
			KEY_O: _zoom_by(0.8)
			KEY_P: _zoom_by(1.0 / 0.8)
			KEY_ESCAPE: get_tree().quit()
