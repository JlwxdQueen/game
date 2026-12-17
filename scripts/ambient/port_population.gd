extends RefCounted

const Population = preload("res://scripts/ambient/ambient_population.gd")
const Layout = preload("res://scripts/district_layout.gd")
const Streets = preload("res://scripts/ambient/street_routes.gd")
const Cars = preload("res://scripts/ambient/car_routes.gd")
const Walks = preload("res://scripts/ambient/walk_routes.gd")
const Traffic = preload("res://scripts/toolkit/traffic_builder.gd")
const CENTER := Vector3(Layout.ROUTE_DEFENSE.x, 0, Layout.HOME.z)


# Shared by the isolated lab and World. An empty profile skips Toolkit planning.
static func attach(host: Node3D, settings: Dictionary, context: Dictionary) -> Population:
	var population := Population.new()
	host.add_child(population)
	var enabled: bool = settings.get("car_limit", 0) > 0 or settings.get("walk_limit", 0) > 0
	var inputs := context.duplicate()
	inputs.protected = [Layout.PLAYER_SPAWN, Layout.CAR_SPAWN, Layout.HOME, Layout.TARGET,
		Layout.YARDS, Layout.DOCKS, Layout.SUPPLIER, Layout.ROUTE_DEFENSE]
	population.configure(routes() if enabled else {}, settings, inputs)
	return population


static func profile() -> Dictionary:
	return {"seed": 905, "car_limit": 2, "walk_limit": 2, "car_speed": 8.0,
		"walk_speed": 1.5, "interval": 0.25, "timeout": 12.0, "gap": 1.0, "safe_radius": 6.0}


static func routes() -> Dictionary:
	var result := Streets.build(Layout.ROADS)
	var graph: Dictionary = result.graph
	var cars := []
	var key := Traffic.key(Vector2(CENTER.x, CENTER.z))
	var nodes := {}
	var departures := {}
	var turns := {}
	for node in graph.nodes:
		nodes[node.id] = node
	for edge in graph.edges:
		if edge.kind == "lane":
			departures[edge.from] = edge.to
		else:
			if not turns.has(edge.from):
				turns[edge.from] = []
			turns[edge.from].append(edge.to)
	for start in departures:
		var end: String = departures[start]
		if nodes[end].junction != key or nodes[start].at[2] != nodes[end].at[2]:
			continue
		var chain := [start, end]
		# Four outer turns around a block. Use the wider turning radius.
		for corner in 4:
			var next := ""
			for target in turns.get(chain[-1], []):
				var a: Array = nodes[chain[-1]].at
				var b: Array = nodes[target].at
				var lane_end: Array = nodes[departures[target]].at
				var delta := Vector2(b[0] - a[0], b[2] - a[2])
				if delta.dot(Vector2(lane_end[0] - b[0], lane_end[2] - b[2])) > 0:
					next = target
					break
			if next.is_empty():
				break
			chain.append_array([next, departures[next]])
		var path := Cars.circuit(graph, chain)
		if path.is_empty():
			result.errors.append({"id": start, "message": "No closed block route"})
		else:
			cars.append(path)

	var walks := []
	for path in Walks.build(Layout.ROADS, Layout.BOUNDS, Layout.WATER):
		var a: Vector3 = path.points[0]
		var b: Vector3 = path.points[1]
		# Use the east side to avoid the non-solid lamp on the west approach.
		if a.z == b.z and a.x > CENTER.x and a.z < CENTER.z and a.distance_to(CENTER) < Layout.ROAD_WIDTH:
			walks.append(Walks.make_path(a.move_toward(b, 9), a))
		if a.x == b.x and a.x > CENTER.x and a.z > CENTER.z and a.distance_to(CENTER) < Layout.ROAD_WIDTH:
			walks.append(Walks.make_path(a.move_toward(b, 7), a))
	return {"car": cars, "walk": walks, "roads": Layout.ROADS, "errors": result.errors}
