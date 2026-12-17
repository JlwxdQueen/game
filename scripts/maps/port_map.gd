extends RefCounted

const PATH := "res://resources/maps/port/port.json"
const OWNERS := ["player", "yard_crew", "arcade", "north_line", "dockers"]
const UNDECIDED := ["05", "09", "13"] # O16


class Plan:
	var map_id := "port"
	var territories := {}
	var _neighbors := {}

	func neighbors(id: String) -> Array:
		return _neighbors.get(id, []).duplicate()

	func unreachable() -> Array:
		var pending := ["01"]
		var remaining := territories.keys()
		while not pending.is_empty():
			var id: String = pending.pop_back()
			if remaining.has(id):
				remaining.erase(id)
				pending.append_array(_neighbors[id])
		return remaining


static func load_map(path: String = PATH) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return _failure("%s: %s" % [path, error_string(FileAccess.get_open_error())])
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return _failure("%s:%d: %s" % [path, json.get_error_line(), json.get_error_message()])
	return build(json.data)


static func build(data: Variant) -> Dictionary:
	var plan := Plan.new()
	if not data is Dictionary or data.get("map_id") != plan.map_id:
		return _failure("map_id: expected port")
	if not data.get("territories") is Array:
		return _failure("port.territories: expected array")
	var expected := []
	for number in range(1, 17):
		expected.append("%02d" % number)
	for entry in data.territories:
		if not entry is Dictionary or not expected.has(entry.get("id")):
			return _failure("territories.id: invalid entry %s" % str(entry))
		var id: String = entry.id
		if plan.territories.has(id):
			return _failure("territories.id: duplicate %s" % id)
		if not entry.get("title") is String or entry.title.strip_edges().is_empty():
			return _failure("territories[%s].title: expected name" % id)
		if not OWNERS.has(entry.get("initial_owner")) and not (
			id in UNDECIDED and entry.get("initial_owner") == ""
		):
			return _failure("territories[%s].initial_owner: invalid owner" % id)
		plan.territories[id] = entry.duplicate(true)
		plan._neighbors[id] = []
	for id in expected:
		if not plan.territories.has(id):
			return _failure("territories.id: missing %s" % id)

	if not data.get("edges") is Array:
		return _failure("port.edges: expected array")
	for pair in data.edges:
		if not pair is Array or pair.size() != 2:
			return _failure("edges: expected pair, got %s" % str(pair))
		for id in pair:
			if not id is String or not plan.territories.has(id):
				return _failure("edges: unknown id %s" % str(id))
		var a: String = pair[0]
		var b: String = pair[1]
		if a == b:
			return _failure("edges: loop at %s" % a)
		if b in plan._neighbors[a]:
			return _failure("edges: duplicate %s-%s" % [a, b])
		plan._neighbors[a].append(b)
		plan._neighbors[b].append(a)
	for links in plan._neighbors.values():
		links.sort()
	var missing := plan.unreachable()
	if not missing.is_empty():
		return _failure("edges: unreachable from 01: %s" % str(missing))
	if data.edges.size() != 27:
		return _failure("port.edges: expected 27 pairs, got %d" % data.edges.size())
	return {"map": plan, "errors": []}


static func _failure(message: String) -> Dictionary:
	return {"map": null, "errors": [message]}
