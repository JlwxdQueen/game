extends RefCounted

var position := Vector3.ZERO
var tangent := Vector3.ZERO
var distance := 0.0
var speed: float
var direction := 1
var _points := PackedVector3Array()
var _target := 1
var _loop: bool
var _return_trip: bool


func _init(path: Dictionary, meters_per_second: float, return_trip := false) -> void:
	speed = meters_per_second
	_loop = path.get("loop", false)
	_return_trip = return_trip
	for point: Vector3 in path.get("points", []):
		if _points.is_empty() or not point.is_equal_approx(_points[-1]):
			_points.append(point)
	if _points.size() < 2:
		return
	if _loop and _points[-1] != _points[0]:
		_points.append(_points[0])
	position = _points[0]
	tangent = position.direction_to(_points[1])


# Return actual travel for gait animation. The caller supplies a per-segment
# clearance check so a turn never shortcuts a blocked corner.
func advance(delta: float, limit := INF, allowed := Callable()) -> float:
	var remaining := minf(speed * delta, limit)
	var moved := 0.0
	while remaining > 0 and _target >= 0 and _target < _points.size():
		var length := position.distance_to(_points[_target])
		var step := minf(remaining, length)
		var next := position.move_toward(_points[_target], step)
		if allowed.is_valid() and not allowed.call(position, next):
			break
		position = next
		distance += step * direction
		moved += step
		remaining -= step
		if step < length:
			break
		_target += direction
		if _target < 0 or _target >= _points.size():
			if _loop:
				_target = 1
				distance = 0.0
			elif _return_trip:
				direction *= -1
				_target += 2 * direction
			else:
				break
		tangent = position.direction_to(_points[_target])
	return moved
