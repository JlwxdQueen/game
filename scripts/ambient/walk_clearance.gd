extends RefCounted

const Routes = preload("res://scripts/ambient/walk_routes.gd")
const RESOLUTION := 0.5
var _query := PhysicsShapeQueryParameters3D.new()


func _init(excluded: Array[RID] = []) -> void:
	_query.exclude = excluded
	var shape := CapsuleShape3D.new()
	shape.radius = Routes.RADIUS
	shape.height = 1.85
	_query.shape = shape


# Call on a physics tick. cast_motion alone ignores initial overlaps.
func clear_segment(a: Vector3, b: Vector3, space: PhysicsDirectSpaceState3D) -> bool:
	var lift: Vector3 = Vector3.UP * (_query.shape.height * 0.5 + 0.02)
	_query.motion = Vector3.ZERO
	_query.transform.origin = a + lift
	if not space.intersect_shape(_query, 1).is_empty():
		return false
	_query.motion = b - a
	if space.cast_motion(_query)[0] < 1.0:
		return false
	_query.motion = Vector3.ZERO
	_query.transform.origin = b + lift
	return space.intersect_shape(_query, 1).is_empty()


func free_paths(paths: Array, space: PhysicsDirectSpaceState3D) -> Array:
	var result := []
	for path in paths:
		var spans := []
		_split(path.points[0], path.points[1], space, spans)
		for span in spans:
			if span[0].distance_to(span[1]) >= Routes.MIN_LENGTH:
				result.append(Routes.make_path(span[0], span[1]))
	return result


# Bisect only blocked sections. Rejoin adjacent clear pieces in travel order.
func _split(a: Vector3, b: Vector3, space: PhysicsDirectSpaceState3D, spans: Array) -> void:
	if clear_segment(a, b, space):
		if not spans.is_empty() and spans[-1][1] == a:
			spans[-1][1] = b
		else:
			spans.append([a, b])
	elif a.distance_to(b) > RESOLUTION:
		var middle := a.lerp(b, 0.5)
		_split(a, middle, space, spans)
		_split(middle, b, space, spans)
