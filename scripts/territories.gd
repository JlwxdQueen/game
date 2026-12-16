extends Node

const Layout = preload("res://scripts/district_layout.gd")

const PLAYER := "player"
const RIVALS := "rivals"
const DISTRICTS := {
	"home": {"title": "Свой двор", "income": 0, "neighbors": ["yards"],
		"position": Layout.HOME, "flag": Vector3(-58, 0, 42)},
	"yards": {"title": "Складской квартал", "income": 60, "neighbors": ["home", "docks"],
		"position": Layout.YARDS, "flag": Vector3(51, 0, 17)},
	"docks": {"title": "Портовые склады", "income": 100, "neighbors": ["yards"],
		"position": Layout.DOCKS, "flag": Vector3(58, 0, -84)},
}

var world: Node3D
var owners: Dictionary = {"home": PLAYER, "yards": RIVALS, "docks": RIVALS}
var selected_id := "yards"
var planned_id := ""
var message := ""
var flags: Dictionary = {}


func _ready() -> void:
	world = get_parent()
	for id: String in DISTRICTS:
		var marker := Node3D.new()
		world.add_child(marker)
		marker.position = DISTRICTS[id].flag
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.65, 1.8, 0.65)
		mesh.mesh = box
		mesh.position.y = 0.9
		mesh.material_override = StandardMaterial3D.new()
		marker.add_child(mesh)
		var label := Label3D.new()
		label.position.y = 2.4
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 32
		label.pixel_size = 0.009
		marker.add_child(label)
		flags[id] = marker
	refresh_flags()


func can_capture(id: String) -> bool:
	if not DISTRICTS.has(id) or owners[id] == PLAYER:
		return false
	for neighbor: String in DISTRICTS[id].neighbors:
		if owners[neighbor] == PLAYER:
			return true
	return false


func first_capturable() -> String:
	for id: String in ["yards", "docks"]:
		if can_capture(id):
			return id
	return ""


func plan_capture(id: String) -> bool:
	if world.economy.phase != world.economy.Phase.PLANNING or not can_capture(id):
		message = "Для захвата нужен соседний чужой квартал и фаза планирования."
		return false
	planned_id = id
	selected_id = id
	message = "Захват запланирован. После начала выездов: 2 — операция."
	return true


func clear_plan() -> void:
	if world.economy.phase == world.economy.Phase.PLANNING:
		planned_id = ""
		message = "Этот ход можно провести без расширения."


func claim(id: String) -> bool:
	if not can_capture(id):
		return false
	owners[id] = PLAYER
	refresh_flags()
	return true


func lose(id: String) -> bool:
	if id == "home" or not owners.has(id) or owners[id] != PLAYER:
		return false
	owners[id] = RIVALS
	refresh_flags()
	return true


func position_of(id: String) -> Vector3:
	return DISTRICTS[id].position


func title_of(id: String) -> String:
	return DISTRICTS[id].title if DISTRICTS.has(id) else "не выбран"


func racket_income() -> int:
	var income := 0
	for id: String in owners:
		if owners[id] == PLAYER:
			income += DISTRICTS[id].income
	return income


func refresh_flags() -> void:
	for id: String in flags:
		var marker: Node3D = flags[id]
		var own: bool = owners[id] == PLAYER
		(marker.get_child(0).material_override as StandardMaterial3D).albedo_color = Color("61b58b") if own else Color("c94743")
		(marker.get_child(1) as Label3D).text = title_of(id) + (" · СВОЙ" if own else " · ШПАНА")


func snapshot() -> Dictionary:
	return {"owners": owners.duplicate(true), "selected_id": selected_id, "planned_id": planned_id}


func restore(data: Dictionary) -> void:
	owners = data.owners.duplicate(true)
	selected_id = data.selected_id
	planned_id = data.planned_id
	message = ""
	refresh_flags()
