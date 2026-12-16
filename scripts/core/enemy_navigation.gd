extends RefCounted

# A bounded, lazy physics grid for one pursuit. It uses real colliders rather
# than district coordinates, so the same enemy works in missions and labs.
const STEP := 1.0
const DETOUR_MARGIN := 6.0
const MAX_DISTANCE := 25.0
const ARRIVAL_DISTANCE := 0.4

var path := PackedVector2Array()
var index := 0
var planned := false


func clear() -> void:
	path.clear()
	index = 0
	planned = false


func direction(actor: CharacterBody3D, goal: Vector3, target: CharacterBody3D) -> Vector3:
	if not planned:
		build_path(actor, goal, target)
	var here := Vector2(actor.global_position.x, actor.global_position.z)
	while index < path.size() and here.distance_to(path[index]) <= ARRIVAL_DISTANCE:
		index += 1
	if index >= path.size():
		return Vector3.ZERO
	var offset := (path[index] - here).normalized()
	return Vector3(offset.x, 0, offset.y)


func build_path(actor: CharacterBody3D, goal: Vector3, target: CharacterBody3D) -> void:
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
	if grid.is_point_solid(from) or grid.is_point_solid(to):
		return
	path = grid.get_point_path(from, to)
	index = 0
