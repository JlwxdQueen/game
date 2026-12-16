extends Node

const Layout = preload("res://scripts/district_layout.gd")

const ROUTES := {
	"safe": {"title": "Безопасный объезд", "cost": 40,
		"points": Layout.SAFE_ROUTE},
	"short": {"title": "Короткий через складской", "cost": 20,
		"points": Layout.SHORT_ROUTE},
}
const HIRE_COST := 100
const REOPEN_COST := 250
const MAX_CREW := 8

var world: Node3D
var route_id := "safe"
var crew := 4
var guards: Dictionary = {"route": 2, "home": 2, "yards": 0, "docks": 0}
var business_active := true
var supply_lost := false
var convoy_loss := 0
var event: Dictionary = {}
var message := ""
var route_visuals: Dictionary = {}


func _ready() -> void:
	world = get_parent()
	for id: String in ROUTES:
		var group := Node3D.new()
		world.add_child(group)
		route_visuals[id] = group
		var points: Array = ROUTES[id].points
		for i in range(points.size() - 1):
			var from: Vector3 = points[i] + Vector3.UP * 0.06
			var to: Vector3 = points[i + 1] + Vector3.UP * 0.06
			var mesh := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.1, 0.025, from.distance_to(to))
			mesh.mesh = box
			var material := StandardMaterial3D.new()
			material.albedo_color = Color("55b9cc") if id == "safe" else Color("e8b957")
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mesh.material_override = material
			group.add_child(mesh)
			mesh.global_position = (from + to) * 0.5
			mesh.look_at(to, Vector3.UP)
	var label := Label3D.new()
	label.text = "ПОСТАВЩИК В ПОРТУ"
	label.position = Layout.SUPPLIER + Vector3.UP * 2.5
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 32
	label.pixel_size = 0.009
	world.add_child(label)
	prepare_turn()


func planning_allowed() -> bool:
	return world.economy.phase == world.economy.Phase.PLANNING and not world.player.dead and not world.paused


func reserve() -> int:
	var assigned := 0
	for value: int in guards.values():
		assigned += value
	return crew - assigned


func choose_route(id: String) -> bool:
	if not planning_allowed() or not ROUTES.has(id):
		return false
	route_id = id
	message = "Маршрут выбран. Проверь угрозу и прогноз."
	refresh_route()
	return true


func adjust_guard(id: String, delta: int) -> bool:
	if not planning_allowed() or not guards.has(id):
		return false
	if id != "route" and world.territories.owners[id] != world.territories.PLAYER:
		message = "Охрана назначается только в свои кварталы."
		return false
	var count: int = guards[id] + delta
	if count < 0 or count > crew or (delta > 0 and reserve() < delta):
		message = "Нужны свободные бойцы: сними охрану с другой точки или найми людей."
		return false
	guards[id] = count
	message = "Охрана перераспределена."
	return true


func hire() -> bool:
	if not planning_allowed() or crew >= MAX_CREW or world.economy.cash < HIRE_COST:
		message = "Нельзя нанять бойца: нужен $100 и свободное место в банде."
		return false
	world.economy.cash -= HIRE_COST
	world.economy.investment_this_turn += HIRE_COST
	crew += 1
	message = "Боец нанят в резерв. Содержание выросло на $10 за ход."
	return true


func reopen_business() -> bool:
	if not planning_allowed() or business_active or world.economy.cash < REOPEN_COST:
		return false
	world.economy.cash -= REOPEN_COST
	world.economy.investment_this_turn += REOPEN_COST
	business_active = true
	supply_lost = false
	message = "Открыта новая точка 1-го уровня и подключена к поставщику."
	return true


func transport_cost() -> int:
	return ROUTES[route_id].cost if business_active else 0


func crew_cost() -> int:
	return 10 + crew * 10


func route_is_hostile() -> bool:
	return route_id == "short" and world.territories.owners.yards != world.territories.PLAYER


func preview_attack() -> Dictionary:
	# Predictable events for the prototype: odd turns attack land, even turns a route.
	# The target never depends on guard allocation, so it cannot move after planning.
	if world.economy.turn % 2 == 0:
		if not business_active:
			return {"kind": "none", "target": "route", "strength": 0, "status": "preview"}
		return {"kind": "route", "target": "route", "strength": 4 if route_is_hostile() else 2, "status": "preview"}
	var target := "home"
	for id: String in ["yards", "docks"]:
		if world.territories.owners[id] == world.territories.PLAYER:
			target = id
	if target == "home" and not business_active:
		return {"kind": "none", "target": target, "strength": 0, "status": "preview"}
	return {"kind": "territory", "target": target, "strength": 2 if target == "home" else 3, "status": "preview"}


func prepare_turn() -> void:
	supply_lost = false
	convoy_loss = 0
	for id: String in ["home", "yards", "docks"]:
		if world.territories.owners[id] != world.territories.PLAYER:
			guards[id] = 0
	event = preview_attack()
	message = ""
	refresh_route()


func begin_operations() -> void:
	if event.get("status", "") != "preview":
		return
	event = preview_attack()
	if event.kind == "none":
		event.status = "none"
	elif guards[event.target] >= event.strength:
		event.status = "auto"
	else:
		event.status = "pending"


func is_pending() -> bool:
	return event.get("status", "") == "pending"


func defense_position() -> Vector3:
	return Layout.ROUTE_DEFENSE if event.target == "route" else world.territories.position_of(event.target)


func resolve_defense(success: bool) -> bool:
	if not is_pending():
		return false
	event.status = "saved" if success else "lost"
	if not success:
		if event.kind == "route":
			supply_lost = true
			convoy_loss = 100
		elif event.target == "home":
			business_active = false
			world.economy.business_level = 1
		else:
			world.territories.lose(event.target)
			guards[event.target] = 0
	refresh_route()
	return true


func attack_text() -> String:
	var data: Dictionary = preview_attack() if world.economy.phase == world.economy.Phase.PLANNING else event
	if data.kind == "none":
		return "Нападений на действующие объекты в этом ходу нет."
	var target: String = "поставка" if data.target == "route" else world.territories.title_of(data.target)
	var status: String = data.status
	if status == "auto":
		return "Охрана сама отбила нападение: %s." % target
	if status == "saved":
		return "Защита успешна: %s сохранена." % target
	if status == "lost":
		if data.kind == "route":
			return "Поставка потеряна: доход точки в этом ходу остановлен."
		if data.target == "home":
			return "Домашняя точка разорена. Восстановление — $250 в планировании."
		return "Квартал потерян: %s." % target
	return "Угроза: %s · сила %d · охрана %d.\n%s" % [target, data.strength, guards[data.target], "Охрана справится сама." if guards[data.target] >= data.strength else "Потребуется личная защита: миссия на клавишу 3."]


func refresh_route() -> void:
	for id: String in route_visuals:
		route_visuals[id].visible = id == route_id and business_active and not supply_lost


func snapshot() -> Dictionary:
	return {"route_id": route_id, "crew": crew, "guards": guards.duplicate(true),
		"business_active": business_active, "supply_lost": supply_lost,
		"convoy_loss": convoy_loss, "event": event.duplicate(true)}


func restore(data: Dictionary) -> void:
	route_id = data.route_id
	crew = data.crew
	guards = data.guards.duplicate(true)
	business_active = data.business_active
	supply_lost = data.supply_lost
	convoy_loss = data.convoy_loss
	event = data.event.duplicate(true)
	message = ""
	refresh_route()
