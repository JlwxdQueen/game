extends RefCounted

# A bounded, lazy physics grid for pursuit. It uses real colliders rather
# than district coordinates, so the same enemy works in missions and labs.
const STEP := 1.0
const DETOUR_MARGIN := 6.0
const MAX_DISTANCE := 25.0
const ARRIVAL_DISTANCE := 0.4
const RETRY_SECONDS := 0.75
const PROGRESS_DISTANCE := 0.1

var path := PackedVector2Array()
var index := 0
var planned := false
var stalled_seconds := 0.0
var progress_index := -1
var best_distance := INF


func clear() -> void:
	path.clear()
	index = 0
	planned = false
	stalled_seconds = 0.0
	progress_index = -1
	best_distance = INF


func direction(actor: CharacterBody3D, goal: Vector3, target: CharacterBody3D, delta: float = 1.0 / 60.0) -> Vector3:
	if not planned:
		build_path(actor, goal, target)
	var here := Vector2(actor.global_position.x, actor.global_position.z)
	while index < path.size() and here.distance_to(path[index]) <= ARRIVAL_DISTANCE:
		index += 1
	# A completed path stays completed. An unavailable route is retried, allowing
	# pursuit to resume when a moving vehicle opens a passage.
	if not path.is_empty() and index >= path.size():
		return Vector3.ZERO
	if not path.is_empty():
		var distance := here.distance_to(path[index])
		if progress_index != index or distance <= best_distance - PROGRESS_DISTANCE:
			progress_index = index
			best_distance = distance
			stalled_seconds = 0.0
		else:
			stalled_seconds += maxf(delta, 0.0)
	else:
		stalled_seconds += maxf(delta, 0.0)
	# Only rebuild on lack of progress, never every frame while following a path.
	if stalled_seconds >= RETRY_SECONDS:
		build_path(actor, goal, target)
		return direction(actor, goal, target, 0.0)
	if path.is_empty():
		return Vector3.ZERO
	var offset := (path[index] - here).normalized()
	return Vector3(offset.x, 0, offset.y)


func build_path(actor: CharacterBody3D, goal: Vector3, target: CharacterBody3D) -> void:
	clear()
	planned = true
	var start := Vector2(actor.global_position.x, actor.global_position.z)
	var finish := Vector2(goal.x, goal.z)
	if start.distance_to(finish) > MAX_DISTANCE:
		return
	var first := Vector2i((start.min(finish) - Vector2.ONE * DETOUR_MARGIN).floor())
	var last := Vector2i((start.max(finish) + Vector2.ONE * DETOUR_MARGIN).ceil())
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(first, last - first + Vector2i.ONE)
	grid.cell_size = Vector2.ONE * STEP
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new()
	# Extra half-cell clearance keeps the segments between samples off corners.
	shape.radius = 0.36 + STEP * 0.5
	shape.height = 1.72
	query.shape = shape
	query.collision_mask = actor.collision_mask
	query.exclude = [actor.get_rid(), target.get_rid()]
	var space := actor.get_world_3d().direct_space_state
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			query.transform = Transform3D(Basis.IDENTITY, Vector3(x * STEP, actor.global_position.y + 0.9, z * STEP))
			if not space.intersect_shape(query, 1).is_empty():
				grid.set_point_solid(Vector2i(x, z))
	var from := Vector2i(start.round())
	var to := Vector2i(finish.round())
	# Never open a blocked cell or use a partial path through an obstacle.
	if grid.is_point_solid(to):
		return
	if grid.is_point_solid(from):
		# After hitting a moving obstacle the rounded start can lie inside the
		# grid's extra clearance. Connect to a nearby free cell only if a real
		# actor-sized capsule can travel there; never punch a hole in the grid.
		shape.radius = 0.36
		query.transform = Transform3D(Basis.IDENTITY, actor.global_position + Vector3.UP * 0.9)
		var nearest := INF
		var found := false
		var center := from
		for x in range(center.x - 2, center.x + 3):
			for z in range(center.y - 2, center.y + 3):
				var cell := Vector2i(x, z)
				if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):
					continue
				var offset := Vector2(cell) - start
				if offset.length_squared() >= nearest:
					continue
				query.motion = Vector3(offset.x, 0, offset.y)
				if space.cast_motion(query)[0] < 1.0:
					continue
				nearest = offset.length_squared()
				from = cell
				found = true
		if not found:
			return
	path = grid.get_point_path(from, to)
	index = 0
