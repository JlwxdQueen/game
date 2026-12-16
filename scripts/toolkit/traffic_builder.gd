@tool
extends RefCounted

static func key(at: Vector2) -> String:
	return "%.3f,%.3f" % [at.x,at.y]

static func plan(network: Dictionary, settings: Dictionary = {}) -> Dictionary:
	var nodes: Array = []
	var edges: Array = []
	var lanes: Array = []
	var spawns: Array = []
	var parking: Array = settings.get("parking",[]).duplicate(true)
	var errors: Array = []
	for segment: Dictionary in network.segments:
		var a := Vector2(segment.a[0],segment.a[1])
		var b := Vector2(segment.b[0],segment.b[1])
		var direction := (b-a).normalized()
		var cuts: Array[Vector2] = [a,b]
		for crossing: Dictionary in network.crossings:
			if crossing.vertical == segment.id or crossing.horizontal == segment.id:
				var point := Vector2(crossing.at[0],crossing.at[1])
				if not cuts.has(point): cuts.append(point)
		cuts.sort_custom(func(x,y): return a.distance_squared_to(x) < a.distance_squared_to(y))
		var count := int(segment.lanes)
		var width := float(segment.width)/count
		for lane in range(count):
			var forward := lane < ceili(count/2.0)
			var travel := direction if forward else -direction
			var offset: Vector2 = Vector2(-direction.y,direction.x)*((lane+.5)*width-segment.width/2)
			var ids: Array = []
			for i in range(cuts.size()):
				var point: Vector2 = cuts[i]+offset
				var id := str(segment.id)+":lane"+str(lane)+":"+str(i)
				nodes.append({"id":id,"at":[point.x,0.2,point.y],"junction":key(cuts[i]),"segment":segment.id})
				ids.append(id)
			for i in range(cuts.size()-1):
				var from: String = ids[i] if forward else ids[i+1]
				var to: String = ids[i+1] if forward else ids[i]
				edges.append({"from":from,"to":to,"kind":"lane","segment":segment.id})
			lanes.append({"id":str(segment.id)+":lane"+str(lane),"direction":[travel.x,travel.y],"width":width,"nodes":ids if forward else reversed(ids)})
			spawns.append({"id":str(segment.id)+":spawn"+str(lane),"node":ids[0] if forward else ids[-1],"direction":[travel.x,travel.y]})
	var by_id := {}
	for node in nodes: by_id[node.id] = node
	var lane_edges := edges.duplicate(true)
	for incoming: Dictionary in lane_edges:
		for outgoing: Dictionary in lane_edges:
			if incoming.segment == outgoing.segment or incoming.to == outgoing.from: continue
			if by_id[incoming.to].junction != by_id[outgoing.from].junction: continue
			var edge := {"from":incoming.to,"to":outgoing.from,"kind":"junction"}
			if not edges.has(edge): edges.append(edge)
	var graph := {"nodes":nodes,"edges":edges,"lanes":lanes,"spawns":spawns,"parking":parking,"routes":[],"errors":errors}
	var space_ids := {}
	for space in parking:
		if not space is Dictionary or not space.has("id") or space_ids.has(space.get("id","")) or not space.get("at",null) is Array or space.at.size() != 3:
			errors.append({"id":str(space.get("id","")) if space is Dictionary else "parking","message":"Invalid/duplicate parking space"})
		else: space_ids[space.id] = true
	for route: Dictionary in settings.get("routes",[]):
		var path := route_path(graph,str(route.get("from","")),str(route.get("to","")))
		if path.is_empty(): errors.append({"id":route.get("id","route"),"message":"Route references absent nodes or disconnected lanes"})
		else: graph.routes.append({"id":route.get("id","route"),"nodes":path})
	return graph

static func reversed(array: Array) -> Array:
	var copy := array.duplicate()
	copy.reverse()
	return copy

static func route_path(graph: Dictionary, start: String, end: String) -> Array:
	var available := {}
	for node in graph.nodes: available[node.id] = true
	if not available.has(start) or not available.has(end): return []
	var previous := {start:""}
	var queue: Array = [start]
	var cursor := 0
	while cursor < queue.size():
		var current: String = queue[cursor]
		cursor += 1
		if current == end: break
		for edge in graph.edges:
			if edge.from == current and not previous.has(edge.to):
				previous[edge.to] = current
				queue.append(edge.to)
	if not previous.has(end): return []
	var path: Array = []
	var current := end
	while not current.is_empty():
		path.push_front(current)
		current = previous[current]
	return path

static func astar(graph: Dictionary) -> AStar3D:
	var result := AStar3D.new()
	var ids := {}
	for node in graph.nodes:
		ids[node.id] = ids.size()
		result.add_point(ids[node.id],Vector3(node.at[0],node.at[1],node.at[2]))
	for edge in graph.edges: result.connect_points(ids[edge.from],ids[edge.to],false)
	return result
