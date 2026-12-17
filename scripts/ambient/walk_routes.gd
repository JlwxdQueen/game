extends RefCounted

# Curb outer edge is 0.475 m beyond the road. Allow another 0.45 m
# for Player's 0.35 m radius and a clearance margin.
const RADIUS := 0.45
const CURB_CLEARANCE := 1.0
const OFFSET := 1.5
const MIN_LENGTH := 2.0
const PAVEMENT_Y := 0.03


static func build(roads: Array, bounds: Rect2, water: Rect2) -> Array:
	var paths := []
	var limits := bounds.grow(-RADIUS)
	if not limits.has_area():
		return paths
	var obstacles := []
	if water.has_area():
		obstacles.append(water.grow(RADIUS))
	for road: Rect2 in roads:
		obstacles.append(road.grow(CURB_CLEARANCE))
	for road: Rect2 in roads:
		var axis := 0 if road.size.x > road.size.y else 1
		var cross := 1 - axis
		for side in [-1, 1]:
			var line: float = road.get_center()[cross] + side * (road.size[cross] / 2 + OFFSET)
			if line < limits.position[cross] or line > limits.end[cross]:
				continue
			var start := maxf(road.position[axis], limits.position[axis])
			var end := minf(road.end[axis], limits.end[axis])
			var intervals := [Vector2(start, end)]
			for obstacle: Rect2 in obstacles:
				if line < obstacle.position[cross] or line > obstacle.end[cross]:
					continue
				intervals = _subtract(intervals, obstacle.position[axis], obstacle.end[axis])
			for span: Vector2 in intervals:
				if span.y - span.x < MIN_LENGTH:
					continue
				var a := Vector3(line, PAVEMENT_Y, line)
				var b := a
				a[axis * 2] = span.x
				b[axis * 2] = span.y
				paths.append(make_path(a, b))
	return paths


static func _subtract(intervals: Array, low: float, high: float) -> Array:
	var kept := []
	for span: Vector2 in intervals:
		if span.x < low:
			kept.append(Vector2(span.x, minf(span.y, low)))
		if span.y > high:
			kept.append(Vector2(maxf(span.x, high), span.y))
	return kept


static func make_path(a: Vector3, b: Vector3) -> Dictionary:
	return {"id": "walk_%s_%s" % [a, b], "kind": "walk",
		"points": PackedVector3Array([a, b]), "junctions": [], "loop": false}
