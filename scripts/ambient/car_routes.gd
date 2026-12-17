extends RefCounted

const Layout = preload("res://scripts/district_layout.gd")
const HALF := Layout.ROAD_WIDTH * 0.5
const SURFACE := 0.06
const ARC_STEPS := 32
const END_INSET := 3.0


static func _point(node: Dictionary) -> Vector3:
	return Vector3(node.at[0], SURFACE, node.at[2])


# Consume ordered node IDs (the format returned by Traffic.route_path).
# Only lane edges can start/end a trip. A turn must link two lane edges.
static func build(graph: Dictionary, ids: Array) -> Dictionary:
	if ids.size() < 2:
		return {}
	var nodes := {}
	for node in graph.nodes:
		nodes[node.id] = node
	var links := {}
	var crossings := {}
	for edge in graph.edges:
		links[[edge.from, edge.to]] = edge.kind
		if edge.kind == "junction":
			crossings[nodes[edge.from].junction] = true
	var lanes := []
	var previous := ""
	for i in range(1, ids.size()):
		var pair := [ids[i - 1], ids[i]]
		var kind: String = links.get(pair, "")
		if kind == "lane":
			var a: Dictionary = nodes[pair[0]]
			var b: Dictionary = nodes[pair[1]]
			var start := _point(a)
			var end := _point(b)
			var forward := start.direction_to(end)
			var entry := start + forward * HALF if crossings.has(a.junction) else start
			var exit := end - forward * HALF if crossings.has(b.junction) else end
			if (exit - entry).dot(forward) <= 0:
				return {}
			lanes.append({"start": entry, "end": exit, "forward": forward, "key": b.junction})
		elif kind != "junction" or previous != "lane":
			return {}
		previous = kind
	if previous != "lane":
		return {}

	# Keep both bumpers away from dead ends and adjacent conflict zones.
	lanes[0].start += lanes[0].forward * END_INSET
	lanes[-1].end -= lanes[-1].forward * END_INSET
	var points := PackedVector3Array()
	var zones := []
	var distance := 0.0
	for i in lanes.size():
		var lane: Dictionary = lanes[i]
		if (lane.end - lane.start).dot(lane.forward) <= 0:
			return {}
		if i == 0:
			points.append(lane.start)
		else:
			var before: Dictionary = lanes[i - 1]
			var enter := distance
			if before.forward == lane.forward:
				distance += before.end.distance_to(lane.start)
				points.append(lane.start)
			else:
				var arc := _turn(before.end, before.forward, lane.start, lane.forward)
				if arc.is_empty():
					return {}
				for point in arc:
					distance += points[-1].distance_to(point)
					points.append(point)
			zones.append({
				"junction": before.key, "enter": enter, "exit": distance,
				"exit_point": lane.start, "outgoing": lane.forward,
			})
		distance += lane.start.distance_to(lane.end)
		points.append(lane.end)
	return {"id": "|".join(ids), "kind": "car", "points": points, "junctions": zones, "loop": false}


# Equal-width, two-lane port streets give a quarter circle tangent to both lanes.
static func _turn(a: Vector3, incoming: Vector3, b: Vector3, outgoing: Vector3) -> PackedVector3Array:
	var arc := PackedVector3Array()
	var radius := (b - a).dot(outgoing)
	if radius <= 0 or incoming.dot(outgoing) != 0 or not is_equal_approx(radius, (b - a).dot(incoming)):
		return arc
	for i in range(1, ARC_STEPS):
		var angle := PI * 0.5 * i / ARC_STEPS
		arc.append(a + radius * (incoming * sin(angle) + outgoing * (1 - cos(angle))))
	arc.append(b)
	return arc


# Repeat the opening lane after the last turn, then join its two halves
# away from the junction. Distances stay relative to the new starting point.
static func circuit(graph: Dictionary, ids: Array) -> Dictionary:
	if ids.size() < 5 or ids.slice(0, 2) != ids.slice(-2):
		return {}
	var path := build(graph, ids)
	if path.is_empty():
		return {}
	var points: PackedVector3Array = path.points
	var shift := points[0].distance_to(points[-1]) * 0.5
	points[0] = points[0].lerp(points[-1], 0.5)
	points[-1] = points[0]
	for zone in path.junctions:
		zone.enter -= shift
		zone.exit -= shift
	path.points = points
	path.loop = true
	path.length = path.junctions[-1].exit + points[-2].distance_to(points[-1])
	return path
