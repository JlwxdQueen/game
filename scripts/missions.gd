extends Node

const Layout = preload("res://scripts/district_layout.gd")

signal started
signal finished(message: String)

enum State { AVAILABLE, ACTIVE, SUCCESS, FAILED }

const CargoScript = preload("res://scripts/mission_cargo.gd")
const PICKUP := Layout.SUPPLIER
const DESTINATION := Layout.DELIVERY_DROP
const CAPTURE_POINT := Layout.YARDS
const INTERACTION_RADIUS := 3.0
## Cargo rests on the hero sedan trunk and remains exposed behind its body collider.
const CARGO_ON_CAR := Vector3(0, 0.4, 2.3)

var world: Node3D
var states: Dictionary = {"delivery": State.AVAILABLE, "capture": State.AVAILABLE, "defense": State.AVAILABLE}
var active_id := ""
var stage := ""
var capture_target_id := ""
var results: Array[Dictionary] = []
var cargo: StaticBody3D
var pickup_marker: Node3D
var delivery_marker: Node3D
var capture_marker: Node3D
var defense_marker: Node3D


func _ready() -> void:
	world = get_parent()
	pickup_marker = make_marker(PICKUP, Color("519dc1"), "ЗАБРАТЬ ГРУЗ")
	delivery_marker = make_marker(DESTINATION, Color("73b98c"), "ДОСТАВКА")
	capture_marker = make_marker(CAPTURE_POINT, Color("c6814b"), "ЗАНЯТЬ ТОЧКУ")
	defense_marker = make_marker(Vector3.ZERO, Color("9778bf"), "ЗАЩИТИТЬ")
	refresh_markers()


func make_marker(at: Vector3, color: Color, text: String) -> Node3D:
	var marker := Node3D.new()
	world.add_child(marker)
	marker.position = at
	var mesh := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = INTERACTION_RADIUS
	cylinder.bottom_radius = INTERACTION_RADIUS
	cylinder.height = 0.035
	cylinder.radial_segments = 24
	mesh.mesh = cylinder
	mesh.position.y = 0.035
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material_override = material
	marker.add_child(mesh)
	var label := Label3D.new()
	label.text = text
	label.position.y = 2.4
	label.font_size = 40
	label.pixel_size = 0.009
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.add_child(label)
	return marker


func start(mission_id: String, territory_id: String = "") -> bool:
	if world.player.dead or world.paused:
		return false
	if world.police.active() or world.arrested:
		world.show_notice("Сначала уйди от полиции")
		return false
	if world.economy.phase != world.economy.Phase.OPERATIONS or world.management_ui.visible or world.territory_map.visible or world.logistics_ui.visible:
		world.show_notice("Сначала начни выезды: Enter")
		return false
	if not states.has(mission_id):
		return false
	if not active_id.is_empty():
		world.show_notice("Сначала заверши текущую операцию или откажись от неё: X")
		return false
	if states[mission_id] != State.AVAILABLE:
		world.show_notice("У этой операции уже есть результат в текущем ходу")
		return false
	if mission_id == "capture":
		var chosen: String = territory_id if not territory_id.is_empty() else world.territories.planned_id
		if not world.territories.can_capture(chosen):
			world.show_notice("Выбери соседний чужой квартал на карте: M")
			return false
		capture_target_id = chosen
	if mission_id == "defense" and not world.logistics.is_pending():
		world.show_notice("Личная защита сейчас не требуется")
		return false
	active_id = mission_id
	states[mission_id] = State.ACTIVE
	if mission_id == "delivery":
		stage = "pickup"
		spawn_cargo(false)
		world.show_notice("Доставка началась · на машине забери груз у синего круга")
	elif mission_id == "capture":
		stage = "fight"
		world.enemy.visible = true
		world.enemy.reset_enemy(Transform3D(Basis.IDENTITY, objective_position() + Vector3(0, 0.1, 0)))
		world.show_notice("Захват: %s · победи охранника и займи круг" % world.territories.title_of(capture_target_id))
	else:
		stage = "fight"
		world.enemy.visible = true
		world.enemy.reset_enemy(Transform3D(Basis.IDENTITY, objective_position() + Vector3(6, 0.1, -3)))
		world.show_notice("Защита началась · победи налётчика и подтверди безопасность: E")
	refresh_markers()
	started.emit()
	return true


func _physics_process(_delta: float) -> void:
	if active_id in ["capture", "defense"] and stage == "fight" and world.enemy.dead:
		stage = "claim"
		world.show_notice("Противник побеждён · войди в круг цели и нажми E")


func objective_position() -> Vector3:
	if active_id == "defense":
		return world.logistics.defense_position()
	if active_id == "delivery":
		return PICKUP if stage == "pickup" else DESTINATION
	return world.territories.position_of(capture_target_id) if not capture_target_id.is_empty() else CAPTURE_POINT


func near_objective() -> bool:
	var actor: Node3D = world.car if world.car.occupied else world.player
	var delta := actor.global_position - objective_position()
	return Vector2(delta.x, delta.z).length() <= INTERACTION_RADIUS


func interact() -> bool:
	if active_id.is_empty() or not near_objective():
		return false
	if active_id == "delivery":
		# On foot, E must still allow entering a nearby car.
		if not world.car.occupied:
			return false
		if world.car.speed_kmh() > 5:
			world.show_notice("Останови машину в круге для погрузки или разгрузки")
			return true
		if stage == "pickup":
			cargo.reparent(world.car, false)
			cargo.position = CARGO_ON_CAR
			stage = "deliver"
			refresh_markers()
			world.show_notice("Груз погружен · довези его до зелёного круга и нажми E")
		else:
			finish(true, "Груз доставлен")
		return true
	if not world.car.occupied:
		if world.enemy.dead:
			finish(true, "Объект защищён" if active_id == "defense" else "Охранник побеждён, точка занята")
		else:
			world.show_notice("Сначала победи охранника")
		return true
	return false


func interaction_hint() -> String:
	if active_id.is_empty() or not near_objective():
		return ""
	if active_id == "delivery" and world.car.occupied:
		if world.car.speed_kmh() > 5:
			return "Остановись в круге"
		return "E — загрузить товар" if stage == "pickup" else "E — разгрузить товар"
	if active_id in ["capture", "defense"] and world.enemy.dead and not world.car.occupied:
		return "E — подтвердить защиту" if active_id == "defense" else "E — занять точку"
	return ""


func finish(success: bool, reason: String) -> bool:
	if active_id.is_empty() or states[active_id] != State.ACTIVE:
		return false
	var mission_id := active_id
	if mission_id == "defense" and not world.logistics.resolve_defense(success):
		return false
	if mission_id == "capture":
		if success and not world.territories.claim(capture_target_id):
			return false
		if world.territories.planned_id == capture_target_id:
			world.territories.planned_id = ""
	states[mission_id] = State.SUCCESS if success else State.FAILED
	results.append({"id": mission_id, "success": success, "reason": reason,
		"territory_id": capture_target_id if mission_id == "capture" else ""})
	active_id = ""
	stage = ""
	remove_cargo()
	refresh_markers()
	finished.emit(("Выполнено: " if success else "Провал: ") + reason + " · свободная игра")
	return true


func abandon() -> bool:
	return finish(false, "Отказ от операции")


func spawn_cargo(carried: bool, health: int = 50) -> void:
	remove_cargo()
	cargo = CargoScript.new()
	if carried:
		world.car.add_child(cargo)
		cargo.position = CARGO_ON_CAR
	else:
		world.add_child(cargo)
		cargo.position = PICKUP
	cargo.health = health
	cargo.update_label()
	cargo.destroyed.connect(func() -> void: finish(false, "Груз уничтожен"))


func remove_cargo() -> void:
	if is_instance_valid(cargo):
		cargo.collision_layer = 0
		cargo.visible = false
		cargo.queue_free()
	cargo = null


func refresh_markers() -> void:
	pickup_marker.visible = active_id == "delivery" and stage == "pickup"
	delivery_marker.visible = active_id == "delivery" and stage == "deliver"
	capture_marker.visible = active_id == "capture" or states.capture == State.SUCCESS
	defense_marker.visible = active_id == "defense"
	if active_id == "defense":
		defense_marker.position = world.logistics.defense_position()
	if not capture_target_id.is_empty():
		capture_marker.position = world.territories.position_of(capture_target_id)
	var material := capture_marker.get_child(0).material_override as StandardMaterial3D
	material.albedo_color = Color("73b98c") if states.capture == State.SUCCESS else Color("c6814b")
	(capture_marker.get_child(1) as Label3D).text = "ТОЧКА ЗАНЯТА" if states.capture == State.SUCCESS else "ЗАНЯТЬ ТОЧКУ"


func snapshot() -> Dictionary:
	return {
		"states": states.duplicate(true), "active_id": active_id, "stage": stage,
		"capture_target_id": capture_target_id,
		"results": results.duplicate(true),
		"cargo_health": cargo.health if is_instance_valid(cargo) else 0,
	}


func restore(data: Dictionary) -> void:
	remove_cargo()
	states = data.states.duplicate(true)
	active_id = data.active_id
	stage = data.stage
	capture_target_id = data.capture_target_id
	results.assign(data.results.duplicate(true))
	if active_id == "delivery":
		spawn_cargo(stage == "deliver", data.cargo_health)
	refresh_markers()


func successful_count() -> int:
	var count := 0
	for result in results:
		if result.success:
			count += 1
	return count


func state_text(mission_id: String) -> String:
	if mission_id == "defense" and states.defense == State.AVAILABLE:
		if world.economy.phase == world.economy.Phase.PLANNING:
			var attack: Dictionary = world.logistics.preview_attack()
			return "понадобится помощь" if attack.strength > world.logistics.guards[attack.target] else "справится охрана"
		return "нужна помощь" if world.logistics.is_pending() else "справляется охрана"
	if mission_id == "capture" and states.capture == State.AVAILABLE:
		if world.territories.first_capturable().is_empty():
			return "все кварталы свои"
		return "цель на карте M" if world.territories.planned_id.is_empty() else world.territories.title_of(world.territories.planned_id)
	match states[mission_id]:
		State.ACTIVE: return "идёт"
		State.SUCCESS: return "выполнена"
		State.FAILED: return "провалена"
	return "доступна"


func objective_text() -> String:
	if active_id.is_empty():
		return "Свободная игра. 1 — доставка · 2 / M — захват · 3 — защита."
	var instruction := "Забери груз на машине" if stage == "pickup" else "Довези груз и разгрузи"
	if active_id == "capture":
		instruction = "Победи охранника" if not world.enemy.dead else "Займи точку пешком: E"
	elif active_id == "defense":
		instruction = "Победи налётчика" if not world.enemy.dead else "Подтверди защиту пешком: E"
	var actor: Node3D = world.car if world.car.occupied else world.player
	var delta := objective_position() - actor.global_position
	var direction: String
	if absf(delta.x) > absf(delta.z):
		direction = "восток →" if delta.x > 0 else "запад ←"
	else:
		direction = "юг ↓" if delta.z > 0 else "север ↑"
	return "%s\nЦель: %d м · %s\nX — отказаться от операции" % [instruction, roundi(Vector2(delta.x, delta.z).length()), direction]
