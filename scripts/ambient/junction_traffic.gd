extends RefCounted

const Clearance = preload("res://scripts/ambient/car_clearance.gd")
const HALF := Clearance.BOX.z * 0.5
const EPS := 0.001

var gap: float
var _owners := {}
var _arrival := {}
var _tick := 0


func _init(following_gap := 1.0) -> void:
	gap = maxf(0.0, following_gap)


func reset() -> void:
	_owners.clear()
	_arrival.clear()
	_tick = 0


func owner(junction: String) -> int:
	return _owners.get(junction, -1)


# Cars have unique nonnegative integer IDs, a CarRoutes path and a RouteStep.
# Use the complete live set once per tick. No cursor moves during arbitration.
func advance(cars: Array, delta: float, clear_segment := Callable()) -> void:
	var limits := plan(cars, clear_segment)
	for car in cars:
		car.step.advance(delta, limits[car.id], clear_segment)


func plan(cars: Array, clear_segment := Callable()) -> Dictionary:
	_tick += 1
	var limits := {}
	var active := {}
	var waiting := {}
	var queues := {}
	for car in cars:
		var step = car.step
		var zone := _next_zone(car)
		var ahead := _free_distance(car, cars, step.position, step.tangent)
		if zone.is_empty():
			# After the last turn, the next stop line lies across the circuit seam.
			if car.path.get("loop", false) and not car.path.junctions.is_empty():
				var next_stop: float = car.path.length - step.distance + car.path.junctions[0].enter - HALF
				ahead = minf(ahead, maxf(0, next_stop))
			limits[car.id] = ahead
			continue
		var key: String = zone.junction
		var to_stop: float = zone.enter - HALF - step.distance
		if owner(key) == car.id and to_stop < -EPS:
			# Never revoke an occupied crossing, even if the exit closes.
			active[key] = car.id
			limits[car.id] = _crossing_limit(car, cars, zone)
			continue
		limits[car.id] = minf(ahead, maxf(0, to_stop))
		if to_stop > EPS or step.speed <= 0:
			continue
		waiting[car.id] = _arrival.get(car.id, _tick)
		if not queues.has(key):
			queues[key] = []
		queues[key].append(car)

	# Rebuild from live IDs: a departed owner's tail or removal frees its zone.
	_owners = active
	_arrival = waiting
	for key in queues:
		if _owners.has(key):
			continue
		var queue: Array = queues[key]
		queue.sort_custom(_earlier)
		for car in queue:
			var zone := _next_zone(car)
			var limit := _crossing_limit(car, cars, zone)
			var required: float = zone.exit + HALF - car.step.distance
			if limit < required:
				continue
			var end: Vector3 = zone.exit_point + zone.outgoing * (HALF + gap)
			if clear_segment.is_valid() and not clear_segment.call(zone.exit_point, end):
				continue
			_owners[key] = car.id
			limits[car.id] = limit
			break
	return limits


func _earlier(a: Dictionary, b: Dictionary) -> bool:
	if _arrival[a.id] == _arrival[b.id]:
		return a.id < b.id
	return _arrival[a.id] < _arrival[b.id]


func _next_zone(car: Dictionary) -> Dictionary:
	for zone in car.path.junctions:
		if car.step.distance < zone.exit + HALF:
			return zone
	return {}


func _crossing_limit(car: Dictionary, cars: Array, zone: Dictionary) -> float:
	var free := _free_distance(car, cars, zone.exit_point, zone.outgoing)
	# End this grant just beyond the tail line, even with a very large delta.
	return maxf(0, zone.exit - car.step.distance + minf(free, HALF + EPS))


# Project onto the common lane, even when two routes have different starts
# or diverge at the next turn. Include a leader still turning off this lane.
func _free_distance(car: Dictionary, cars: Array, origin: Vector3, forward: Vector3) -> float:
	var free := INF
	for other in cars:
		if other.id == car.id:
			continue
		var offset: Vector3 = other.step.position - origin
		var along := offset.dot(forward)
		if along <= 0 or absf(offset.dot(forward.cross(Vector3.UP))) >= Clearance.BOX.x:
			continue
		free = minf(free, maxf(0, along - 2 * HALF - gap))
	return free
