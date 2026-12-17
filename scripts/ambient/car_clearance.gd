extends RefCounted

const Roads = preload("res://scripts/toolkit/road_builder.gd")
# Mirrors and bumpers included. At 32 chords per quarter turn each corner
# travels < 0.13 m during a heading change, covered by the horizontal margin.
const SIZE := Vector3(2.19, 1.55, 4.43)
const MARGIN := 0.15
const BOX := SIZE + Vector3(MARGIN * 2, 0, MARGIN * 2)
var _query := PhysicsShapeQueryParameters3D.new()


func _init(excluded: Array[RID] = []) -> void:
	_query.exclude = excluded
	var shape := BoxShape3D.new()
	shape.size = BOX
	_query.shape = shape


func clear_segment(a: Vector3, b: Vector3, space: PhysicsDirectSpaceState3D) -> bool:
	if a == b:
		return false
	var lift := Vector3.UP * BOX.y * 0.5
	_query.transform = Transform3D(Basis.looking_at(b - a), a + lift)
	_query.motion = Vector3.ZERO
	if not space.intersect_shape(_query, 1).is_empty():
		return false
	_query.motion = b - a
	if space.cast_motion(_query)[0] < 1.0:
		return false
	_query.motion = Vector3.ZERO
	_query.transform.origin = b + lift
	return space.intersect_shape(_query, 1).is_empty()


# Conservative swept bounds must fit the union of road rectangles, including
# at the seam between a turn and its exit. Run once after static scene setup.
func accepts(path: Dictionary, roads: Array, space: PhysicsDirectSpaceState3D) -> bool:
	var points: PackedVector3Array = path.get("points", PackedVector3Array())
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		if not clear_segment(a, b, space):
			return false
		var forward := a.direction_to(b).abs()
		var size := Vector2(forward.x, forward.z) * BOX.z + Vector2(forward.z, forward.x) * BOX.x
		var start := Rect2(Vector2(a.x, a.z) - size / 2, size)
		var end := Rect2(Vector2(b.x, b.z) - size / 2, size)
		var uncovered := [start.merge(end)]
		for road: Rect2 in roads:
			var pieces := []
			for piece in uncovered:
				pieces.append_array(Roads.subtract(piece, road))
			uncovered = pieces
			if uncovered.is_empty():
				break
		if not uncovered.is_empty():
			return false
	return points.size() >= 2
