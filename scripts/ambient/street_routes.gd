extends RefCounted

const Roads = preload("res://scripts/toolkit/road_builder.gd")
const Traffic = preload("res://scripts/toolkit/traffic_builder.gd")


# Prepare once per layout. Node heights and spawns are Toolkit metadata.
static func build(roads: Array) -> Dictionary:
	var axes: Array = []
	var errors: Array = []
	for i in roads.size():
		if not roads[i] is Rect2:
			errors.append({"id": str(i), "message": "Expected a road Rect2"})
			continue
		var road: Rect2 = roads[i]
		var id := "street_%s_%s" % [Traffic.key(road.position), Traffic.key(road.size)]
		if not road.is_finite() or not road.has_area() or road.size.x == road.size.y:
			errors.append({"id": id, "message": "Expected a finite, positive, non-square road"})
			continue
		var horizontal := road.size.x > road.size.y
		var center := road.get_center()
		var start := [road.position.x, center.y] if horizontal else [center.x, road.position.y]
		var finish := [road.end.x, center.y] if horizontal else [center.x, road.end.y]
		axes.append({
			"id": id, "points": [start, finish],
			"width": minf(road.size.x, road.size.y), "lanes": 2,
		})

	axes.sort_custom(func(a, b): return a.id < b.id)
	var network := Roads.plan(axes)
	var graph := Traffic.plan(network)
	errors.append_array(network.errors)
	errors.append_array(graph.errors)
	return {"graph": graph, "errors": errors}
