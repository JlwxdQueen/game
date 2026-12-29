extends Node3D

const PortPopulation = preload("res://scripts/ambient/port_population.gd")
const VehicleTransfer = preload("res://scripts/core/vehicle_transfer.gd")
const InputBindings = preload("res://scripts/core/input_bindings.gd")
const CameraFollow = preload("res://scripts/presentation/camera_follow.gd")
const CameraSettings = preload("res://scripts/presentation/camera_settings.gd")
const CAR_EXITS := VehicleTransfer.CAR_EXITS
const PRACTICE_RADIUS := 16.0
const Layout = preload("res://scripts/district_layout.gd")
const DistrictBuilder = preload("res://scripts/district_builder.gd")
const MinimapScript = preload("res://scripts/minimap.gd")

const PlayerScript = preload("res://scripts/player.gd")
const CarScript = preload("res://scripts/car.gd")
const TargetScript = preload("res://scripts/target.gd")
const CrosshairScript = preload("res://scripts/crosshair.gd")
const EnemyScript = preload("res://scripts/enemy.gd")
const MissionsScript = preload("res://scripts/missions.gd")
const EconomyScript = preload("res://scripts/economy.gd")
const ManagementScript = preload("res://scripts/management_ui.gd")
const TerritoriesScript = preload("res://scripts/territories.gd")
const TerritoryMapScript = preload("res://scripts/territory_map.gd")
const LogisticsScript = preload("res://scripts/logistics.gd")
const LogisticsUIScript = preload("res://scripts/logistics_ui.gd")
const PoliceScript = preload("res://scripts/police.gd")

# Override before entering the tree. Ordinary sessions keep both limits at zero.
var population_profile: Dictionary = {}
var population: PortPopulation.Population
var player: CharacterBody3D
var car: CharacterBody3D
var camera: Camera3D
var status_label: Label
var hint_label: Label
var help_label: Label
var ammo_label: Label
var target_label: Label
var target: StaticBody3D
var crosshair: Control
var free_roam_shot := false
var shot_effects: Array[Dictionary] = []
var enemy: CharacterBody3D
var health_label: Label
var enemy_label: Label
var death_panel: Control
var damage_overlay: ColorRect
var checkpoint: Dictionary = {}
var initial_checkpoint: Dictionary = {}
var missions: Node
var mission_label: Label
var death_text: Label
var economy: Node
var management_ui: Control
var territories: Node
var territory_map: Control
var map_return_to_management := false
var logistics: Node
var logistics_ui: Control
var logistics_return_to_management := false
var police: CharacterBody3D
var police_label: Label
var minimap: Control
var arrested := false
var paused := false
var notice := ""
var notice_time := 0.0
var camera_position := Vector3.ZERO
var camera_follow := CameraFollow.new()
var camera_settings: CameraSettings
var _camera_driving := false


func _ready() -> void:
	configure_inputs()
	build_environment()
	DistrictBuilder.new().build(self)
	player = PlayerScript.new()
	add_child(player)
	preload("res://scripts/presentation/hero_visual.gd").install(player)
	player.position = Layout.PLAYER_SPAWN
	player.pistol.shot_committed.connect(on_shot_committed)
	player.pistol.fired.connect(on_pistol_fired)
	player.pistol.feedback.connect(show_notice)
	player.died.connect(on_player_died)
	target = TargetScript.new()
	add_child(target)
	target.position = Layout.TARGET
	car = CarScript.new()
	add_child(car)
	car.position = Layout.CAR_SPAWN
	enemy = EnemyScript.new()
	add_child(enemy)
	enemy.position = Layout.YARDS + Vector3.UP * 0.1
	var contact_shadows := preload("res://scripts/contact_shadows.gd").new()
	add_child(contact_shadows)
	contact_shadows.follow(car, Vector2(2.6, 6.2), 0.42)
	contact_shadows.follow(player, Vector2(0.95, 0.85), 0.32)
	contact_shadows.follow(enemy, Vector2(0.95, 0.85), 0.32)
	enemy.player = player
	enemy.fired.connect(on_enemy_fired)
	enemy.defeated.connect(func() -> void: show_notice("Противник побеждён · Backspace — повторить тест"))
	camera = Camera3D.new()
	camera.fov = 49.0
	camera.far = 250.0
	add_child(camera)
	camera.current = true
	player.camera = camera
	player.screen_relative_movement = true
	process_physics_priority = 1
	_reset_camera()
	camera_settings = CameraSettings.new()
	camera_settings.follow = camera_follow
	add_child(camera_settings)
	camera_settings.closed.connect(_close_camera_settings)
	territories = TerritoriesScript.new()
	add_child(territories)
	missions = MissionsScript.new()
	add_child(missions)
	missions.started.connect(capture_checkpoint)
	missions.finished.connect(on_mission_finished)
	economy = EconomyScript.new()
	add_child(economy)
	logistics = LogisticsScript.new()
	add_child(logistics)
	police = PoliceScript.new()
	police.world = self
	add_child(police)
	police.escaped.connect(on_police_escaped)
	police.arrested.connect(on_police_arrested)
	build_hud()
	var management_layer := CanvasLayer.new()
	management_layer.layer = 10
	add_child(management_layer)
	management_ui = ManagementScript.new()
	management_ui.world = self
	management_layer.add_child(management_ui)
	territory_map = TerritoryMapScript.new()
	territory_map.world = self
	management_layer.add_child(territory_map)
	logistics_ui = LogisticsUIScript.new()
	logistics_ui.world = self
	management_layer.add_child(logistics_ui)
	population = PortPopulation.attach(self, population_profile, {
		"camera": camera, "player": player, "car": car, "enemy": enemy, "patrol": police,
		"protected_now": _population_protected_positions,
	})
	capture_checkpoint()
	initial_checkpoint = checkpoint.duplicate(true)
	refresh_simulation()


func configure_inputs() -> void:
	preload("res://scripts/core/input_bindings.gd").configure()


func build_environment() -> void:
	preload("res://scripts/presentation/city_environment.gd").build(self)


func block(title: String, size: Vector3, at: Vector3, color: Color, solid: bool = true) -> Node3D:
	return preload("res://scripts/presentation/primitive_factory.gd").block(self, title, size, at, color, solid)


func build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	damage_overlay = ColorRect.new()
	damage_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	damage_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	damage_overlay.color = Color(0.7, 0.04, 0.03, 0)
	canvas.add_child(damage_overlay)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(margin)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.065, 0.09, 0.88)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	panel.add_theme_stylebox_override("panel", style)
	margin.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	var title := Label.new()
	title.text = "ПОРТОВЫЙ РАЙОН / PS2 МАТЕРИАЛЫ"
	title.add_theme_color_override("font_color", Color("f4cd32"))
	title.add_theme_font_size_override("font_size", 19)
	column.add_child(title)
	status_label = Label.new()
	column.add_child(status_label)
	health_label = Label.new()
	health_label.add_theme_font_size_override("font_size", 18)
	column.add_child(health_label)
	enemy_label = Label.new()
	enemy_label.add_theme_font_size_override("font_size", 15)
	column.add_child(enemy_label)
	help_label = Label.new()
	help_label.add_theme_font_size_override("font_size", 14)
	column.add_child(help_label)
	ammo_label = Label.new()
	ammo_label.add_theme_font_size_override("font_size", 18)
	ammo_label.add_theme_color_override("font_color", Color("f4cd32"))
	column.add_child(ammo_label)
	target_label = Label.new()
	target_label.add_theme_font_size_override("font_size", 15)
	column.add_child(target_label)
	var mission_margin := MarginContainer.new()
	mission_margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	mission_margin.position = Vector2(-362, 18)
	mission_margin.size = Vector2(340, 0)
	canvas.add_child(mission_margin)
	var mission_panel := PanelContainer.new()
	mission_panel.add_theme_stylebox_override("panel", style)
	mission_margin.add_child(mission_panel)
	mission_label = Label.new()
	mission_label.custom_minimum_size.x = 304
	mission_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mission_label.add_theme_font_size_override("font_size", 17)
	mission_panel.add_child(mission_label)
	crosshair = CrosshairScript.new()
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(crosshair)
	minimap = MinimapScript.new()
	minimap.world = self
	minimap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	minimap.position = Vector2(22, -282)
	canvas.add_child(minimap)
	hint_label = Label.new()
	hint_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hint_label.position = Vector2(-960, -65)
	hint_label.size = Vector2(920, 50)
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.add_theme_font_size_override("font_size", 18)
	hint_label.add_theme_color_override("font_color", Color("fff1b1"))
	hint_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	hint_label.add_theme_constant_override("shadow_outline_size", 6)
	canvas.add_child(hint_label)
	police_label = Label.new()
	police_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	police_label.position = Vector2(-960, -115)
	police_label.size = Vector2(920, 40)
	police_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	police_label.add_theme_font_size_override("font_size", 18)
	police_label.add_theme_color_override("font_color", Color("b8d9ff"))
	police_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	police_label.add_theme_constant_override("shadow_outline_size", 6)
	canvas.add_child(police_label)
	death_panel = CenterContainer.new()
	death_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	death_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(death_panel)
	var death_box := PanelContainer.new()
	death_box.add_theme_stylebox_override("panel", style)
	death_panel.add_child(death_box)
	death_text = Label.new()
	death_text.text = "ВЫ ПОГИБЛИ\n\nEnter — повторить с контрольной точки\nПозиции, здоровье и патроны восстановятся"
	death_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_text.add_theme_font_size_override("font_size", 23)
	death_box.add_child(death_text)
	death_panel.visible = false


func _camera_running() -> bool:
	return not paused and not player.dead and not arrested and not management_ui.visible and not territory_map.visible and not logistics_ui.visible and not camera_settings.active


func _physics_process(delta: float) -> void:
	if not _camera_running() or not player.is_physics_processing():
		return
	if _camera_driving != car.occupied:
		camera_follow.set_actor_driving(car.occupied)
		_camera_driving = car.occupied
	if car.occupied:
		var forward: Vector3 = -car.global_basis.z
		var actual: Vector3 = car.get_real_velocity()
		camera_follow.advance_drive(Vector2(forward.x, forward.z), Vector2(actual.x, actual.z), car.is_on_wall(), delta)
	else:
		camera_follow.advance_walk(delta)
	_place_camera()


func _process(delta: float) -> void:
	if _camera_running():
		update_camera(delta)
		notice_time = maxf(0, notice_time - delta)
		target.tick(delta)
		update_shot_effects(delta)
		crosshair.hit_remaining = maxf(0.0, crosshair.hit_remaining - delta)
	crosshair.visible = _camera_running() and not car.occupied
	crosshair.queue_redraw()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if crosshair.visible else Input.MOUSE_MODE_VISIBLE
	death_panel.visible = player.dead or arrested
	minimap.visible = not player.dead and not arrested and not management_ui.visible and not territory_map.visible and not logistics_ui.visible
	police_label.text = police.status_text()
	if not police.active() and economy.phase == EconomyScript.Phase.OPERATIONS and missions.active_id.is_empty() and not car.occupied:
		police_label.text = "Тренировка у мишени · без розыска · P — погоня" if in_practice_area() else "Выстрел на улице вызовет полицию · P — погоня"
	police_label.visible = not player.dead and not arrested
	mission_label.text = "ХОД %d · $%d\n\n1 · Доставка — %s\n2 · Захват — %s\n3 · Защита — %s\n\n%s\n\nУспехов: %d\nL — поставки и охрана\nM — карта · B — бизнес\nN — завершить ход" % [economy.turn, economy.cash, missions.state_text("delivery"), missions.state_text("capture"), missions.state_text("defense"), missions.objective_text(), missions.successful_count()]
	damage_overlay.color.a = 0.12 if player.hurt_remaining > 0 else 0.0
	health_label.text = "ЗДОРОВЬЕ   %d / %d" % [player.health, player.MAX_HEALTH]
	health_label.add_theme_color_override("font_color", Color("f0846c") if player.health <= 40 else Color("c4e6b1"))
	enemy_label.text = "Противник: %d / %d · %s" % [enemy.health, enemy.MAX_HEALTH, enemy.state_text()]
	enemy_label.visible = not enemy.dead and player.global_position.distance_to(enemy.global_position) < 28 and not car.occupied
	var pistol: Node3D = player.pistol
	ammo_label.text = "ПИСТОЛЕТ   %d / %d   ·   запас %d" % [pistol.magazine, pistol.MAGAZINE_SIZE, pistol.reserve]
	if pistol.reload_remaining > 0.0:
		ammo_label.text += "   ·   перезарядка %.1f с" % pistol.reload_remaining
	elif pistol.magazine == 0:
		ammo_label.text += "   ·   R — перезарядить" if pistol.reserve > 0 else "   ·   патронов нет"
	target_label.text = "Мишень: %d / %d   ·   Попадания: %d   ·   Сбита: %d" % [target.health, target.MAX_HEALTH, target.hits, target.knockdowns]
	target_label.visible = not car.occupied and missions.active_id.is_empty() and in_practice_area()
	if car.occupied:
		status_label.text = "ЗА РУЛЁМ  ·  %d км/ч" % car.speed_kmh()
		help_label.text = "W/S — газ/тормоз · A/D — поворот · Пробел — дрифт\nE — выйти · V — обзор карты · P — погоня"
	else:
		status_label.text = "ПЕШКОМ  ·  Игрок — жёлтая стрелка на карте"
		help_label.text = "WASD · Shift — бег · Мышь — прицел · ЛКМ — огонь\nE — машина · R — перезарядка · V — обзор карты"
	help_label.text += "\nC — %s %.0f° · H — авто lead %s · K — настройки" % [camera_follow.mode_name(), rad_to_deg(camera_follow.yaw), "on" if camera_follow.lead_enabled else "off"]
	if player.dead or arrested:
		hint_label.text = ""
	elif paused or camera_settings.active:
		hint_label.text = "ПАУЗА · Esc — продолжить"
	elif notice_time > 0:
		hint_label.text = notice
	elif not missions.interaction_hint().is_empty():
		hint_label.text = missions.interaction_hint()
	elif not car.occupied and VehicleTransfer.can_enter(player, car):
		hint_label.text = "E — сесть в машину"
	else:
		hint_label.text = ""


func _place_camera() -> void:
	camera.global_position = camera_follow.camera_position()
	camera.look_at(camera_follow.look_target(), Vector3.UP)


func _reset_camera() -> void:
	var target: Vector3 = car.global_position if car.occupied else player.global_position
	camera_position = target
	var forward: Vector3 = -car.global_basis.z
	var initial_yaw := atan2(-forward.x, -forward.z) if car.occupied else 0.0
	camera_follow.reset(target, initial_yaw, car.occupied)
	_camera_driving = car.occupied
	_place_camera()
	_update_camera_fade(target)


func update_camera(delta: float) -> void:
	var target: Vector3 = car.global_position if car.occupied else player.global_position
	# Preserve the public base-center contract, including direct callers.
	camera_follow.center = camera_position
	camera_follow.follow_position(target, delta)
	camera_position = camera_follow.center
	_place_camera()
	_update_camera_fade(target)


func _update_camera_fade(target: Vector3) -> void:
	# Fade only buildings actually blocking the camera's view of the controlled actor.
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, target + Vector3.UP)
	query.exclude = [car.get_rid(), player.get_rid()]
	var obscured: Array[Node3D] = []
	for i in 5:
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or not hit.collider.is_in_group("camera_obstacle"):
			break
		obscured.append(hit.collider)
		var excluded: Array[RID] = query.exclude
		excluded.append(hit.collider.get_rid())
		query.exclude = excluded
	for building in get_tree().get_nodes_in_group("camera_obstacle"):
		var opacity := 0.85 if building in obscured else 0.0
		if building.get_meta("camera_fade", -1.0) == opacity:
			continue
		building.set_meta("camera_fade", opacity)
		for mesh in building.find_children("*", "GeometryInstance3D", true, false):
			mesh.transparency = opacity


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	if camera_settings.active:
		if event.is_action_pressed("camera_settings", false, true) or event.is_action_pressed("pause_game"):
			camera_settings.close()
		return
	if player.dead or arrested:
		if event.is_action_pressed("retry"):
			restore_checkpoint(checkpoint)
		elif event.is_action_pressed("reset"):
			reset_positions()
		return
	if event.is_action_pressed("reset"):
		reset_positions()
		return
	if logistics_ui.visible:
		if event.is_action_pressed("logistics") or event.is_action_pressed("pause_game"):
			close_logistics()
		return
	if event.is_action_pressed("logistics"):
		open_logistics()
		return
	if territory_map.visible:
		if event.is_action_pressed("territory_map") or event.is_action_pressed("pause_game"):
			close_map()
		elif event.is_action_pressed("delivery_mission"):
			territory_map.select_district("home")
		elif event.is_action_pressed("capture_mission"):
			territory_map.select_district("yards")
		elif event.is_action_pressed("map_docks"):
			territory_map.select_district("docks")
		elif event.is_action_pressed("retry"):
			confirm_map_selection()
		return
	if event.is_action_pressed("territory_map"):
		open_map()
		return
	if event.is_action_pressed("retry"):
		if economy.phase == EconomyScript.Phase.PLANNING:
			begin_turn()
		elif economy.phase == EconomyScript.Phase.RESULTS:
			next_turn()
		return
	if event.is_action_pressed("management"):
		if management_ui.visible:
			close_management()
		elif not paused:
			open_management()
		return
	if event.is_action_pressed("upgrade_business"):
		if not paused:
			upgrade_business()
		return
	if event.is_action_pressed("end_turn"):
		if not paused:
			end_turn()
		return
	if management_ui.visible:
		if event.is_action_pressed("pause_game"):
			close_management()
		return
	if event.is_action_pressed("pause_game"):
		paused = not paused
		if paused:
			player.pistol.shot_requested = false
		refresh_simulation()
		return
	if paused:
		return
	if event.is_action_pressed("camera_settings", false, true):
		camera_settings.open()
		player.pistol.shot_requested = false
		refresh_simulation()
		return
	if event.is_action_pressed("camera_mode", false, true):
		camera_follow.set_mode((camera_follow.mode + 1) % 3)
		return
	if event.is_action_pressed("camera_lead", false, true):
		camera_follow.lead_enabled = not camera_follow.lead_enabled
		return
	if event.is_action_pressed("camera_less_lead", false, true) or event.is_action_pressed("camera_more_lead", false, true):
		var adjustment := 0.05 if event.is_action_pressed("camera_more_lead", false, true) else -0.05
		camera_follow.configure_lead(camera_follow.lead_seconds + adjustment, camera_follow.lead_max, camera_follow.lead_reverse_max)
		return
	if event.is_action_pressed("reset"):
		reset_positions()
	elif event.is_action_pressed("delivery_mission"):
		missions.start("delivery")
	elif event.is_action_pressed("capture_mission"):
		if territories.planned_id.is_empty():
			open_map()
		else:
			start_capture(territories.planned_id)
	elif event.is_action_pressed("abandon_mission"):
		missions.abandon()
	elif event.is_action_pressed("map_docks"):
		start_defense()
	elif event.is_action_pressed("police_test"):
		start_chase()
	elif event.is_action_pressed("minimap_overview"):
		minimap.toggle_overview()
	elif event.is_action_pressed("fire") and not car.occupied:
		player.pistol.request_fire()
	elif event.is_action_pressed("reload") and not car.occupied:
		player.pistol.try_reload()
	elif event.is_action_pressed("interact"):
		if missions.interact():
			return
		if car.occupied:
			exit_car()
		elif VehicleTransfer.try_enter(player, car):
			camera_follow.set_actor_driving(true)
			_camera_driving = true
			show_notice("W — газ · A/D — поворот · Пробел — дрифт")
		else:
			show_notice("Подойди ближе к бордовой машине")


func _population_protected_positions() -> Array[Vector3]:
	var positions: Array[Vector3] = [target.global_position]
	for offset in CAR_EXITS:
		positions.append(car.global_transform * offset)
	if is_instance_valid(missions.cargo):
		positions.append(missions.cargo.global_position)
	if not missions.active_id.is_empty():
		positions.append(missions.objective_position())
	return positions


func exit_car() -> void:
	match VehicleTransfer.try_exit(player, car):
		VehicleTransfer.ExitResult.EXITED:
			camera_follow.set_actor_driving(false)
			_camera_driving = false
		VehicleTransfer.ExitResult.TOO_FAST:
			show_notice("Сначала останови машину")
		VehicleTransfer.ExitResult.NO_SPACE:
			show_notice("Нет места для выхода — отъедь от препятствия")


func reset_positions() -> void:
	restore_checkpoint(initial_checkpoint)
	show_notice("Новый тест · результаты операций сброшены")


func restore_checkpoint(data: Dictionary) -> void:
	camera_settings.panel.hide()
	checkpoint = data.duplicate(true)
	paused = false
	arrested = false
	car.occupied = checkpoint.driving
	car.global_transform = checkpoint.car_transform
	car.reset_motion()
	player.set_driving(checkpoint.driving)
	player.restore_health(checkpoint.health)
	player.global_transform = checkpoint.player_transform
	player.pistol.reset_ammo()
	player.pistol.magazine = checkpoint.magazine
	player.pistol.reserve = checkpoint.reserve
	enemy.restore(checkpoint.enemy_state)
	enemy.visible = checkpoint.enemy_visible
	target.reset_target()
	target.global_transform = checkpoint.target_transform
	territories.restore(checkpoint.territories)
	logistics.restore(checkpoint.logistics)
	missions.restore(checkpoint.missions)
	economy.restore(checkpoint.economy)
	police.restore(checkpoint.police)
	population.reset()
	for effect in shot_effects:
		effect.node.queue_free()
	shot_effects.clear()
	crosshair.hit_remaining = 0.0
	_reset_camera()
	death_panel.visible = false
	management_ui.visible = economy.phase != EconomyScript.Phase.OPERATIONS
	territory_map.visible = false
	logistics_ui.visible = false
	refresh_simulation()
	show_notice("Контрольная точка восстановлена · можно продолжать")


func capture_checkpoint() -> void:
	# Mission starts and accepted results update the in-memory checkpoint.
	if player.dead or arrested:
		return
	checkpoint = {
		"player_transform": player.global_transform,
		"car_transform": car.global_transform,
		"enemy_transform": enemy.global_transform,
		"enemy_state": enemy.snapshot(),
		"driving": car.occupied,
		"missions": missions.snapshot(),
		"economy": economy.snapshot(),
		"territories": territories.snapshot(),
		"logistics": logistics.snapshot(),
		"police": police.snapshot(),
		"enemy_visible": enemy.visible,
		"target_transform": target.global_transform,
		"health": player.health,
		"magazine": player.pistol.magazine,
		"reserve": player.pistol.reserve,
	}


func set_simulation_enabled(enabled: bool) -> void:
	player.set_physics_process(enabled)
	car.set_physics_process(enabled)
	enemy.set_physics_process(enabled)
	missions.set_physics_process(enabled)
	police.set_physics_process(enabled)
	population.set_enabled(enabled)


func _close_camera_settings() -> void:
	player.block_held_movement()
	car.block_held_movement()
	refresh_simulation()


func refresh_simulation() -> void:
	set_simulation_enabled(_camera_running() and economy.phase == EconomyScript.Phase.OPERATIONS)


func open_map() -> void:
	if player.dead or arrested or paused:
		return
	logistics_ui.visible = false
	map_return_to_management = management_ui.visible
	management_ui.visible = false
	territory_map.visible = true
	player.pistol.shot_requested = false
	refresh_simulation()


func close_map() -> void:
	territory_map.visible = false
	management_ui.visible = map_return_to_management or economy.phase != EconomyScript.Phase.OPERATIONS
	refresh_simulation()


func confirm_map_selection() -> bool:
	if player.dead or arrested or paused:
		return false
	if economy.phase == EconomyScript.Phase.PLANNING:
		if not territories.plan_capture(territories.selected_id):
			return false
		capture_checkpoint()
		close_map()
		return true
	return start_capture(territories.selected_id)


func clear_capture_plan() -> void:
	if player.dead or arrested or paused:
		return
	territories.clear_plan()
	capture_checkpoint()


func start_capture(id: String) -> bool:
	if player.dead or arrested or paused or economy.phase != EconomyScript.Phase.OPERATIONS or not territories.can_capture(id):
		territories.message = "Можно захватить только соседний чужой квартал во время выездов."
		return false
	if not missions.active_id.is_empty() or missions.states.capture != missions.State.AVAILABLE:
		territories.message = "Заверши текущую операцию; один захват за ход."
		return false
	territories.selected_id = id
	territory_map.visible = false
	logistics_ui.visible = false
	management_ui.visible = false
	refresh_simulation()
	return missions.start("capture", id)


func open_management() -> void:
	if player.dead or arrested or paused:
		return
	territory_map.visible = false
	logistics_ui.visible = false
	management_ui.visible = true
	player.pistol.shot_requested = false
	refresh_simulation()


func close_management() -> void:
	if economy.phase != EconomyScript.Phase.OPERATIONS:
		return
	management_ui.visible = false
	refresh_simulation()


func upgrade_business() -> bool:
	if player.dead or arrested or paused:
		return false
	var upgraded: bool = economy.upgrade()
	if upgraded:
		capture_checkpoint()
	return upgraded


func begin_turn() -> bool:
	if player.dead or arrested or paused or not economy.begin_operations():
		return false
	management_ui.visible = false
	logistics_ui.visible = false
	logistics.begin_operations()
	player.restore_health()
	player.pistol.reset_ammo()
	refresh_simulation()
	capture_checkpoint()
	show_notice("1 — доставка · 2 / M — захват с карты · B — бизнес · N — итоги")
	return true


func end_turn() -> bool:
	if player.dead or arrested or paused:
		return false
	if not economy.settle():
		show_notice(economy.message)
		return false
	open_management()
	capture_checkpoint()
	return true


func next_turn() -> bool:
	if player.dead or arrested or paused or not economy.next_turn():
		return false
	# Reset this small test arena while retaining the economy and its ledger.
	car.occupied = false
	car.global_transform = initial_checkpoint.car_transform
	car.reset_motion()
	player.set_driving(false)
	player.global_transform = initial_checkpoint.player_transform
	player.restore_health()
	player.pistol.reset_ammo()
	target.reset_target()
	target.global_transform = initial_checkpoint.target_transform
	missions.restore(initial_checkpoint.missions)
	territories.planned_id = ""
	logistics.prepare_turn()
	police.clear_chase()
	population.reset()
	prepare_territory_guard()
	for effect in shot_effects:
		effect.node.queue_free()
	shot_effects.clear()
	crosshair.hit_remaining = 0.0
	_reset_camera()
	management_ui.visible = true
	territory_map.visible = false
	logistics_ui.visible = false
	refresh_simulation()
	capture_checkpoint()
	return true


func open_logistics() -> void:
	if player.dead or arrested or paused:
		return
	logistics_return_to_management = management_ui.visible or territory_map.visible or economy.phase != EconomyScript.Phase.OPERATIONS
	management_ui.visible = false
	territory_map.visible = false
	logistics_ui.visible = true
	player.pistol.shot_requested = false
	refresh_simulation()


func close_logistics() -> void:
	logistics_ui.visible = false
	management_ui.visible = logistics_return_to_management or economy.phase != EconomyScript.Phase.OPERATIONS
	refresh_simulation()


func choose_supply_route(id: String) -> bool:
	var changed: bool = logistics.choose_route(id)
	if changed:
		capture_checkpoint()
	return changed


func adjust_guard(id: String, delta: int) -> bool:
	var changed: bool = logistics.adjust_guard(id, delta)
	if changed:
		capture_checkpoint()
	return changed


func hire_guard() -> bool:
	var changed: bool = logistics.hire()
	if changed:
		capture_checkpoint()
	return changed


func reopen_business() -> bool:
	var changed: bool = logistics.reopen_business()
	if changed:
		capture_checkpoint()
	return changed


func start_defense() -> bool:
	if player.dead or arrested or paused or economy.phase != EconomyScript.Phase.OPERATIONS or not logistics.is_pending():
		return false
	if not missions.active_id.is_empty() or missions.states.defense != missions.State.AVAILABLE:
		show_notice("Сначала заверши активную операцию")
		return false
	management_ui.visible = false
	territory_map.visible = false
	logistics_ui.visible = false
	refresh_simulation()
	return missions.start("defense")


func prepare_territory_guard() -> void:
	var id: String = territories.first_capturable()
	if id.is_empty():
		var data: Dictionary = initial_checkpoint.enemy_state.duplicate(true)
		data.health = 0
		data.dead = true
		enemy.restore(data)
		enemy.visible = false
	else:
		enemy.visible = true
		enemy.reset_enemy(Transform3D(Basis.IDENTITY, territories.position_of(id) + Vector3(0, 0.1, 0)))


func in_practice_area() -> bool:
	return player.global_position.distance_squared_to(target.global_position) <= PRACTICE_RADIUS * PRACTICE_RADIUS


func start_chase() -> bool:
	if player.dead or arrested or paused or economy.phase != EconomyScript.Phase.OPERATIONS:
		return false
	if management_ui.visible or territory_map.visible or logistics_ui.visible:
		return false
	if not missions.active_id.is_empty():
		show_notice("Тестовая погоня доступна между миссиями")
		return false
	if police.active():
		show_notice("Розыск уже идёт — потеряй контакт с патрулём")
		return false
	var previous := checkpoint
	capture_checkpoint()
	if not police.start_chase():
		checkpoint = previous
		show_notice("Нет свободного места для патруля · выедь на улицу")
		return false
	show_notice("РОЗЫСК · уезжай или скройся за зданиями на 5 секунд")
	return true


func on_police_escaped() -> void:
	capture_checkpoint()
	show_notice("Розыск снят · ты ушёл от патруля")


func on_police_arrested() -> void:
	camera_settings.panel.hide()
	arrested = true
	player.pistol.shot_requested = false
	player.pistol.cancel_reload()
	enemy.cancel_aim()
	set_simulation_enabled(false)
	death_panel.visible = true
	death_text.text = "ВАС ЗАДЕРЖАЛИ\n\nEnter — повторить с контрольной точки\nРезультаты прошлых операций сохранятся\nBackspace — начать тест заново"


func on_player_died() -> void:
	camera_settings.panel.hide()
	logistics_ui.visible = false
	territory_map.visible = false
	management_ui.visible = false
	set_simulation_enabled(false)
	enemy.cancel_aim()
	death_panel.visible = true
	death_text.text = "ВЫ ПОГИБЛИ\n\nEnter — повторить операцию" if not missions.active_id.is_empty() else "ВЫ ПОГИБЛИ\n\nEnter — продолжить с контрольной точки"
	death_text.text += "\nПринятые результаты операций сохранятся\nBackspace — начать весь тест заново"


func on_mission_finished(message: String) -> void:
	capture_checkpoint()
	show_notice(message)


func on_shot_committed() -> void:
	# Damage can finish a mission synchronously before fired is emitted.
	free_roam_shot = missions.active_id.is_empty() and economy.phase == EconomyScript.Phase.OPERATIONS


func on_pistol_fired(origin: Vector3, endpoint: Vector3, hit_target: bool) -> void:
	add_shot_effect(origin, endpoint, hit_target)
	if hit_target:
		crosshair.hit_remaining = 0.16
	if not free_roam_shot:
		return
	free_roam_shot = false
	if police.active():
		police.report_shot(player.global_position)
	elif not in_practice_area():
		start_chase()


func on_enemy_fired(origin: Vector3, endpoint: Vector3, _hit_player: bool) -> void:
	add_shot_effect(origin, endpoint, false, Color("ff875f"))


func add_shot_effect(origin: Vector3, endpoint: Vector3, hit_target: bool, tracer_color: Color = Color("ffe5a0")) -> void:
	var length := origin.distance_to(endpoint)
	if length > 0.01:
		var tracer := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.035, 0.035, length)
		tracer.mesh = mesh
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = tracer_color
		tracer.material_override = material
		add_child(tracer)
		tracer.global_position = (origin + endpoint) * 0.5
		tracer.look_at(endpoint, Vector3.UP)
		shot_effects.append({"node": tracer, "remaining": 0.065})
	var impact := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.12
	sphere.height = 0.24
	impact.mesh = sphere
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("ff9654") if hit_target else Color("fff2c0")
	impact.material_override = material
	add_child(impact)
	impact.global_position = endpoint
	shot_effects.append({"node": impact, "remaining": 0.1})


func update_shot_effects(delta: float) -> void:
	for index in range(shot_effects.size() - 1, -1, -1):
		shot_effects[index].remaining -= delta
		if shot_effects[index].remaining <= 0.0:
			shot_effects[index].node.queue_free()
			shot_effects.remove_at(index)


func show_notice(message: String) -> void:
	notice = message
	notice_time = 3.0
