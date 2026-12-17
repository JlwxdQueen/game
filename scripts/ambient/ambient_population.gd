extends Node3D

const Walks = preload("res://scripts/ambient/walk_clearance.gd")
const Cars = preload("res://scripts/ambient/car_clearance.gd")
const Walker = preload("res://scripts/ambient/walker_view.gd")
const Sedan = preload("res://scripts/ambient/sedan_view.gd")
const Step = preload("res://scripts/ambient/route_step.gd")
const Traffic = preload("res://scripts/ambient/junction_traffic.gd")
const WalkRoutes = preload("res://scripts/ambient/walk_routes.gd")

var agents := {"car": [], "walk": []}
var errors := []
var _routes := {}
var _profile := {}
var _context := {}
var _paths := {}
var _enabled := false
var _cursor := {}
var _cooldown := 0.0
var _next_id := 0
var _rng := RandomNumberGenerator.new()
var _traffic := Traffic.new()
var _cars := Cars.new()
var _walks := Walks.new()


func _init() -> void:
	set_physics_process(false)


func configure(routes: Dictionary, profile: Dictionary, context: Dictionary) -> void:
	_routes = routes
	_profile = profile.duplicate(true)
	_context = context
	_traffic = Traffic.new(profile.get("gap", 1.0))
	reset()


func set_enabled(value: bool) -> void:
	_enabled = value
	set_physics_process(value and (_limit("car") > 0 or _limit("walk") > 0))


func reset() -> void:
	for kind in agents:
		for agent in agents[kind]:
			agent.view.hide()
			agent.view.queue_free()
		agents[kind].clear()
	_traffic.reset()
	_next_id = 0
	_cooldown = 0
	_cursor.clear()
	_rng.seed = _profile.get("seed", 0)
	_paths.clear()
	errors = _routes.get("errors", []).duplicate()
	set_enabled(_enabled)


func _limit(kind: String) -> int:
	return maxi(0, _profile.get(kind + "_limit", 0))


func _actors() -> Array:
	var result := []
	for key in ["player", "car", "enemy", "patrol"]:
		var actor = _context.get(key)
		if is_instance_valid(actor) and actor.is_inside_tree() and actor.collision_layer != 0:
			result.append(actor)
	return result


# Ignore mobile actors only for the static survey. Live queries include them.
func _prepare(space: PhysicsDirectSpaceState3D) -> void:
	var excluded: Array[RID] = []
	for actor in _actors():
		excluded.append(actor.get_rid())
	var survey := Cars.new(excluded)
	var walks := Walks.new(excluded)
	for kind in agents:
		_paths[kind] = []
		if _limit(kind) == 0:
			continue
		if _profile.get(kind + "_speed", 0.0) <= 0:
			errors.append({"id": kind, "message": "Missing or nonpositive speed"})
			continue
		for path in _routes.get(kind, []):
			if not path is Dictionary or not path.has("id") or not path.get("points") is PackedVector3Array:
				errors.append({"id": kind, "message": "Invalid path"})
				continue
			if path.points.size() < 2 or (kind == "walk" and path.points.size() != 2):
				errors.append({"id": path.id, "message": "Invalid point count"})
				continue
			if kind == "walk":
				var pieces := walks.free_paths([path], space)
				if not pieces.is_empty():
					_paths.walk.append_array(pieces)
					continue
			elif _valid_circuit(path) and survey.accepts(path, _routes.get("roads", []), space):
				_paths.car.append(path)
				continue
			errors.append({"id": path.id, "message": "No clear route"})
		if not _paths[kind].is_empty():
			_cursor[kind] = _rng.randi_range(0, _paths[kind].size() - 1)


func _valid_circuit(path: Dictionary) -> bool:
	if not path.get("loop", false) or path.points[0] != path.points[-1]:
		return false
	if not path.get("junctions") is Array or path.junctions.is_empty():
		return false
	var previous := 0.0
	for zone in path.junctions:
		if not zone is Dictionary or not zone.has_all(["junction", "enter", "exit", "exit_point", "outgoing"]):
			return false
		if zone.enter <= previous or zone.exit <= zone.enter:
			return false
		previous = zone.exit
	return path.junctions[0].enter > Traffic.HALF and path.get("length", 0) > previous + Traffic.HALF


func _offscreen(at: Vector3, kind: String) -> bool:
	var camera: Camera3D = _context.get("camera")
	if not is_instance_valid(camera) or not camera.is_inside_tree():
		return false
	var radius := 3.0 if kind == "car" else 1.3
	for plane: Plane in camera.get_frustum():
		if plane.distance_to(at + Vector3.UP) > radius:
			return true
	return false


func _available(path: Dictionary, kind: String) -> bool:
	var at: Vector3 = path.points[0]
	if not _offscreen(at, kind):
		return false
	var radius: float = _profile.get("safe_radius", 6.0)
	for actor in _actors():
		if at.distance_to(actor.global_position) < radius:
			return false
	for point: Vector3 in _context.get("protected", []):
		if at.distance_to(point) < radius:
			return false
	var current: Callable = _context.get("protected_now", Callable())
	if current.is_valid():
		for point: Vector3 in current.call():
			if at.distance_to(point) < radius:
				return false
	for other in agents[kind]:
		if other.path.id == path.id:
			return false
		if kind == "walk":
			var pair := Geometry3D.get_closest_points_between_segments(at, path.points[1],
				other.path.points[0], other.path.points[1])
			if pair[0].distance_to(pair[1]) <= 2 * WalkRoutes.RADIUS:
				return false
		elif at.distance_to(other.step.position) < Cars.BOX.z + _traffic.gap:
			return false
	return true


func _try_spawn(kind: String, allowed: Callable) -> void:
	if agents[kind].size() >= _limit(kind) or _paths[kind].is_empty():
		return
	var path: Dictionary = _paths[kind][_cursor[kind]]
	_cursor[kind] = (_cursor[kind] + 1) % _paths[kind].size()
	if not _available(path, kind):
		return
	var step := Step.new(path, _profile[kind + "_speed"], kind == "walk")
	if not allowed.call(step.position, step.position + step.tangent * 0.1):
		return
	var view: Node3D = Walker.new() if kind == "walk" else Sedan.new()
	add_child(view)
	agents[kind].append({"id": _next_id, "path": path, "step": step, "view": view, "wait": 0.0})
	_next_id += 1


func _physics_process(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	if _paths.is_empty():
		_prepare(space)
		if _paths.walk.is_empty() and _paths.car.is_empty():
			set_physics_process(false)
			return
	var car_check := _cars.clear_segment.bind(space)
	var walk_check := _walks.clear_segment.bind(space)
	_cooldown -= delta
	if _cooldown <= 0:
		_try_spawn("car", car_check)
		_try_spawn("walk", walk_check)
		_cooldown = _profile.get("interval", 0.5)
	var limits := _traffic.plan(agents.car, car_check)
	for kind in agents:
		for agent in agents[kind].duplicate():
			var step = agent.step
			var moved: float
			if kind == "walk":
				moved = step.advance(delta, INF, walk_check)
				agent.view.pose(step.position, step.tangent, moved)
			else:
				moved = step.advance(delta, limits[agent.id], car_check)
				agent.view.pose(step.position, step.tangent)
			agent.wait = 0.0 if moved > 0 else agent.wait + delta
			if agent.wait >= _profile.get("timeout", 12.0) and _offscreen(step.position, kind):
				agents[kind].erase(agent)
				agent.view.hide()
				agent.view.queue_free()
