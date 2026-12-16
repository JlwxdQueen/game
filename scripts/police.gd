extends CharacterBody3D

const Layout = preload("res://scripts/district_layout.gd")

signal escaped
signal arrested

enum State { IDLE, PURSUIT, SEARCHING, ARRESTED }

const MAX_SPEED := 17.0
const SIGHT_RANGE := 28.0
const ESCAPE_SECONDS := 5.0
const ARREST_SECONDS := 2.5
const GRID_STEP := 2.0
const CLEARANCE := 2.3

var world: Node3D
var state := State.IDLE
var last_seen := Vector3.ZERO
var unseen_seconds := 0.0
var arrest_seconds := 0.0
var flash_clock := 0.0
var grid := AStarGrid2D.new()
var path := PackedVector2Array()
var path_index := 0
var repath_remaining := 0.0
var lamps: Array[MeshInstance3D] = []
var body_shape: BoxShape3D


func _ready() -> void:
	name = "Police"
	floor_snap_length = 0.4
	body_shape = BoxShape3D.new()
	body_shape.size = Vector3(1.9, 1.35, 4.0)
	var collider := CollisionShape3D.new()
	collider.shape = body_shape
	collider.position.y = 0.675
	add_child(collider)
	add_box(Vector3(1.9, 0.65, 4), Vector3(0, 0.75, 0), Color("e4e9e9"))
	add_box(Vector3(1.65, 0.65, 1.9), Vector3(0, 1.38, 0), Color("283645"))
	add_box(Vector3(1.98, 0.22, 3.4), Vector3(0, 0.8, 0), Color("263644"))
	add_box(Vector3(1.45, 0.4, 0.06), Vector3(0, 1.4, -0.98), Color("83bacd"))
	add_box(Vector3(1.45, 0.4, 0.06), Vector3(0, 1.4, 0.98), Color("83bacd"))
	for x in [-1.0, 1.0]:
		for z in [-1.25, 1.25]:
			add_box(Vector3(0.25, 0.65, 0.72), Vector3(x, 0.34, z), Color("17232d"))
	for x in [-0.6, 0.6]:
		add_box(Vector3(0.4, 0.18, 0.06), Vector3(x, 0.8, -2.03), Color("fff3b9"))
	lamps.append(add_box(Vector3(0.55, 0.18, 0.34), Vector3(-0.35, 1.8, 0), Color("ee4b4d")))
	lamps.append(add_box(Vector3(0.55, 0.18, 0.34), Vector3(0.35, 1.8, 0), Color("4d95ff")))
	for lamp in lamps:
		(lamp.material_override as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	build_grid()
	clear_chase()


func add_box(size: Vector3, offset: Vector3, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position = offset
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material_override = material
	add_child(mesh)
	return mesh


func build_grid() -> void:
	grid.region = Rect2i(Vector2i(floori(Layout.BOUNDS.position.x / GRID_STEP), floori(Layout.BOUNDS.position.y / GRID_STEP)), Vector2i(ceili(Layout.BOUNDS.size.x / GRID_STEP) + 1, ceili(Layout.BOUNDS.size.y / GRID_STEP) + 1))
	grid.cell_size = Vector2(GRID_STEP, GRID_STEP)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.update()
	for x in range(grid.region.position.x, grid.region.end.x):
		for z in range(grid.region.position.y, grid.region.end.y):
			if not Layout.DRIVABLE_BOUNDS.has_point(Vector2(x * GRID_STEP, z * GRID_STEP)):
				grid.set_point_solid(Vector2i(x, z), true)
	for obstacle in get_tree().get_nodes_in_group("police_obstacle"):
		for child in obstacle.get_children():
			if not child is CollisionShape3D or not child.shape is BoxShape3D:
				continue
			var half: Vector3 = child.shape.size * 0.5 + Vector3(CLEARANCE, 0, CLEARANCE)
			var center: Vector3 = child.global_position
			if center.y - child.shape.size.y * 0.5 > 2.3:
				continue
			var min_cell := Vector2i(ceili((center.x - half.x) / GRID_STEP), ceili((center.z - half.z) / GRID_STEP))
			var max_cell := Vector2i(floori((center.x + half.x) / GRID_STEP), floori((center.z + half.z) / GRID_STEP))
			for x in range(maxi(min_cell.x, grid.region.position.x), mini(max_cell.x + 1, grid.region.end.x)):
				for z in range(maxi(min_cell.y, grid.region.position.y), mini(max_cell.y + 1, grid.region.end.y)):
					grid.set_point_solid(Vector2i(x, z), true)


func active() -> bool:
	return state != State.IDLE


func target_actor() -> CharacterBody3D:
	return world.car if world.car.occupied else world.player


func nearest_cell(point: Vector3) -> Vector2i:
	var requested := Vector2i(roundi(point.x / GRID_STEP), roundi(point.z / GRID_STEP))
	requested.x = clampi(requested.x, grid.region.position.x, grid.region.end.x - 1)
	requested.y = clampi(requested.y, grid.region.position.y, grid.region.end.y - 1)
	if not grid.is_point_solid(requested):
		return requested
	for radius in range(1, 10):
		var best := requested
		var distance := INF
		for dx in range(-radius, radius + 1):
			for dz in range(-radius, radius + 1):
				var cell := requested + Vector2i(dx, dz)
				if grid.region.has_point(cell) and not grid.is_point_solid(cell):
					var d := Vector2(cell.x * GRID_STEP - point.x, cell.y * GRID_STEP - point.z).length_squared()
					if d < distance:
						distance = d
						best = cell
		if distance < INF:
			return best
	return Vector2i.ZERO


func clear_view(from: Vector3, actor: CharacterBody3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.05, actor.global_position + Vector3.UP * 1.05, 1)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider == actor


func has_contact() -> bool:
	var actor := target_actor()
	return global_position.distance_to(actor.global_position) <= SIGHT_RANGE and clear_view(global_position, actor)


func start_chase() -> bool:
	if active():
		return false
	var actor := target_actor()
	var preferred: Vector3 = actor.global_position + actor.global_transform.basis.z * 16.0
	var candidates: Array[Dictionary] = []
	for x in range(grid.region.position.x, grid.region.end.x):
		for z in range(grid.region.position.y, grid.region.end.y):
			var cell := Vector2i(x, z)
			if grid.is_point_solid(cell):
				continue
			var point := Vector3(x * GRID_STEP, 0.1, z * GRID_STEP)
			var distance := point.distance_to(actor.global_position)
			if distance >= 12 and distance <= 20:
				candidates.append({"point": point, "score": point.distance_squared_to(preferred)})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score < b.score)
	var found := false
	for candidate in candidates:
		var point: Vector3 = candidate.point
		if not clear_view(point, actor):
			continue
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = body_shape
		var direction: Vector3 = actor.global_position - point
		var spawn_basis := Basis(Vector3.UP, atan2(-direction.x, -direction.z))
		query.transform = Transform3D(spawn_basis, point + Vector3(0, 0.675, 0))
		query.collision_mask = 1
		query.exclude = [get_rid()]
		if get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			global_position = point
			found = true
			break
	if not found:
		return false
	var facing := actor.global_position
	facing.y = global_position.y
	look_at(facing, Vector3.UP)
	state = State.PURSUIT
	last_seen = actor.global_position
	unseen_seconds = 0.0
	arrest_seconds = 0.0
	flash_clock = 0.0
	velocity = Vector3.ZERO
	repath_remaining = 0.0
	path.clear()
	visible = true
	collision_layer = 1
	collision_mask = 1
	return true


# A report supplies one location, never visual contact or a new arrest timer.
func report_shot(at: Vector3) -> void:
	if state not in [State.PURSUIT, State.SEARCHING]:
		return
	last_seen = at
	unseen_seconds = 0.0
	repath_remaining = 0.0


func _physics_process(delta: float) -> void:
	if state in [State.IDLE, State.ARRESTED] or world.player.dead:
		return
	flash_clock += delta
	var alternate := int(flash_clock * 4.0) % 2 == 0
	(lamps[0].material_override as StandardMaterial3D).albedo_color = Color("ff5353") if alternate else Color("50262c")
	(lamps[1].material_override as StandardMaterial3D).albedo_color = Color("24416c") if alternate else Color("559cff")
	var contact := has_contact()
	var actor := target_actor()
	if contact:
		state = State.PURSUIT
		last_seen = actor.global_position
		unseen_seconds = 0.0
	else:
		state = State.SEARCHING
		unseen_seconds += delta
		if unseen_seconds >= ESCAPE_SECONDS:
			clear_chase()
			escaped.emit()
			return
	navigate(delta, last_seen, contact)
	var distance := Vector2(global_position.x - actor.global_position.x, global_position.z - actor.global_position.z).length()
	var limit := 5.0 if world.car.occupied else 3.1
	var actor_speed := Vector2(actor.velocity.x, actor.velocity.z).length()
	if contact and distance <= limit and actor_speed < 2.0 and Vector2(velocity.x, velocity.z).length() < 3.0:
		arrest_seconds += delta
		if arrest_seconds >= ARREST_SECONDS:
			state = State.ARRESTED
			velocity = Vector3.ZERO
			arrested.emit()
	else:
		arrest_seconds = 0.0


func navigate(delta: float, goal: Vector3, contact: bool) -> void:
	repath_remaining -= delta
	if repath_remaining <= 0.0:
		path = grid.get_point_path(nearest_cell(global_position), nearest_cell(goal), true)
		path_index = 1 if path.size() > 1 else 0
		repath_remaining = 0.45
	var here := Vector2(global_position.x, global_position.z)
	while path_index < path.size() and here.distance_to(path[path_index]) < 0.8:
		path_index += 1
	var desired_speed := 0.0
	if path_index < path.size():
		var direction := (path[path_index] - here).normalized()
		var forward := Vector2(-global_transform.basis.z.x, -global_transform.basis.z.z)
		var alignment := forward.dot(direction)
		rotation.y = rotate_toward(rotation.y, atan2(-direction.x, -direction.y), 3.0 * delta)
		desired_speed = MAX_SPEED if alignment > 0.9 else (4.0 if alignment > 0.25 else 0.0)
	var distance := here.distance_to(Vector2(goal.x, goal.z))
	var stop_distance := 4.4 if world.car.occupied else 2.5
	if contact and distance < stop_distance:
		desired_speed = 0.0
	var speed := Vector2(velocity.x, velocity.z).length()
	speed = move_toward(speed, desired_speed, (12.0 if desired_speed > speed else 22.0) * delta)
	var forward := -global_transform.basis.z
	velocity.x = forward.x * speed
	velocity.z = forward.z * speed
	velocity.y = -0.1 if is_on_floor() else velocity.y - 24 * delta
	move_and_slide()


func clear_chase() -> void:
	state = State.IDLE
	visible = false
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	unseen_seconds = 0.0
	arrest_seconds = 0.0
	path.clear()
	path_index = 0
	repath_remaining = 0.0


func status_text() -> String:
	if state == State.IDLE:
		return "P — тестовая полицейская погоня"
	if state == State.ARRESTED:
		return "ВАС ЗАДЕРЖАЛИ"
	if arrest_seconds > 0.0:
		return "★ РОЗЫСК · УХОДИ! Задержание через %.1f с" % maxf(0, ARREST_SECONDS - arrest_seconds)
	if state == State.SEARCHING:
		return "★ ПОИСК · Без новых сведений: %.1f / %.1f с" % [unseen_seconds, ESCAPE_SECONDS]
	return "★ РОЗЫСК · Патруль видит тебя · оторвись или скройся за зданиями"


func snapshot() -> Dictionary:
	return {"state": state, "transform": global_transform, "velocity": velocity,
		"last_seen": last_seen, "unseen_seconds": unseen_seconds,
		"arrest_seconds": arrest_seconds, "flash_clock": flash_clock}


func restore(data: Dictionary) -> void:
	clear_chase()
	state = data.state
	global_transform = data.transform
	velocity = data.velocity
	last_seen = data.last_seen
	unseen_seconds = data.unseen_seconds
	arrest_seconds = data.arrest_seconds
	flash_clock = data.flash_clock
	visible = active()
	collision_layer = 1 if active() else 0
	collision_mask = 1 if active() else 0
