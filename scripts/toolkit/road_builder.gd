@tool
extends RefCounted
const Primitive = preload("res://scripts/presentation/primitive_factory.gd")
const Materials = preload("res://scripts/city_materials.gd")

static func rect(segment: Dictionary, extra: float = 0.0) -> Rect2:
	var a := Vector2(segment.a[0], segment.a[1])
	var b := Vector2(segment.b[0], segment.b[1])
	var half := float(segment.width) * 0.5 + extra
	return Rect2(Vector2(a.x - half, minf(a.y, b.y)), Vector2(half * 2, absf(a.y - b.y))) if a.x == b.x else Rect2(Vector2(minf(a.x, b.x), a.y - half), Vector2(absf(a.x - b.x), half * 2))

static func plan(roads: Array) -> Dictionary:
	var segments: Array = []
	var errors: Array = []
	var ids := {}
	var library := preload("res://scripts/toolkit/asset_library.gd").new()
	library.scan()
	for road in roads:
		var id := str(road.get("id", ""))
		var points: Array = road.get("points", [])
		var template: Dictionary = library.entries.get(road.get("template","street_2lane"),{})
		if template.get("kind","") != "road":
			errors.append({"id":id,"message":"Unknown road template"})
			continue
		var width := float(road.get("width",template.get("width",14)))
		var lanes := int(road.get("lanes",template.get("lanes",2)))
		var sidewalk := float(road.get("sidewalk",template.get("sidewalk",3)))
		if id.is_empty() or ids.has(id) or points.size() < 2 or width < 4 or width > 40 or lanes < 1 or lanes > 6 or sidewalk < 0 or sidewalk > 10:
			errors.append({"id":id,"message":"Invalid road id, points, width, lanes or sidewalk"})
			continue
		ids[id] = true
		for i in range(points.size() - 1):
			if not points[i] is Array or not points[i + 1] is Array or points[i].size() != 2 or points[i + 1].size() != 2:
				errors.append({"id":id,"message":"Control points must be [x,z]"})
				continue
			var a := Vector2(points[i][0], points[i][1])
			var b := Vector2(points[i + 1][0], points[i + 1][1])
			if a == b or (a.x != b.x and a.y != b.y):
				errors.append({"id":id,"at":points[i],"message":"Only nonzero orthogonal segments supported"})
				continue
			segments.append({"id":id + ":" + str(i),"road":id,"a":points[i],"b":points[i+1],"width":width,"lanes":lanes,"sidewalk":sidewalk,"furniture":road.get("furniture",false)})
	var crossings: Array = []
	for i in range(segments.size()):
		for j in range(i + 1, segments.size()):
			var a: Dictionary = segments[i]
			var b: Dictionary = segments[j]
			var av: bool = a.a[0] == a.b[0]
			var bv: bool = b.a[0] == b.b[0]
			if av == bv:
				if rect(a).intersects(rect(b)):
					errors.append({"id":a.id,"other":b.id,"message":"Overlapping parallel roads"})
				continue
			var v: Dictionary = a if av else b
			var h: Dictionary = b if av else a
			var at := Vector2(v.a[0], h.a[1])
			if at.y >= minf(v.a[1],v.b[1]) and at.y <= maxf(v.a[1],v.b[1]) and at.x >= minf(h.a[0],h.b[0]) and at.x <= maxf(h.a[0],h.b[0]):
				crossings.append({"at":[at.x,at.y],"vertical":v.id,"horizontal":h.id,"width_x":v.width,"width_z":h.width})
	return {"segments":segments,"crossings":crossings,"errors":errors}

static func box(parent: Node3D, title: String, area: Rect2, y: float, thickness: float, kind: String, tint: Color, solid: bool = false) -> Node3D:
	var node := Primitive.block(parent,title,Vector3(area.size.x,thickness,area.size.y),Vector3(area.get_center().x,y,area.get_center().y),tint,solid)
	Materials.apply(node,kind,tint)
	return node

static func build(parent: Node3D, network: Dictionary) -> void:
	var painted: Array[Rect2] = []
	var surfaces: Array = []
	for segment in network.segments: surfaces.append({"id":segment.id,"rect":rect(segment)})
	for crossing in network.crossings:
		var size := Vector2(crossing.width_x,crossing.width_z)
		surfaces.append({"id":"junction","rect":Rect2(Vector2(crossing.at[0],crossing.at[1])-size/2,size)})
	for surface in surfaces:
		var pieces: Array[Rect2] = [surface.rect]
		for previous in painted:
			var remaining: Array[Rect2] = []
			for piece in pieces: remaining.append_array(subtract(piece,previous))
			pieces = remaining
		for piece in pieces:
			var node := box(parent,"Road",piece,0.015,0.02,"asphalt",Color("a0a5a6"))
			node.set_meta("road_id",surface.id)
			painted.append(piece)
	for segment: Dictionary in network.segments:
		var vertical: bool = segment.a[0] == segment.b[0]
		var length: float = absf(segment.b[1]-segment.a[1]) if vertical else absf(segment.b[0]-segment.a[0])
		var axis := Vector2.DOWN if vertical else Vector2.RIGHT
		var start := Vector2(minf(segment.a[0],segment.b[0]),minf(segment.a[1],segment.b[1]))
		for step in range(ceili(length / 2.0)):
			var distance := minf(2.0,length-step*2)
			var center := start + axis * (step*2 + distance*0.5)
			var crossing := false
			for other: Dictionary in network.segments:
				if other.id != segment.id and rect(other).grow(0.5).has_point(center): crossing = true
			if crossing: continue
			if step % 4 == 0:
				for boundary in range(1,int(segment.lanes)):
					var offset: float = -segment.width/2+boundary*segment.width/segment.lanes
					var mark := center+(Vector2.RIGHT if vertical else Vector2.DOWN)*offset
					var mark_size := Vector2(.13,1.8) if vertical else Vector2(1.8,.13)
					box(parent,"LaneDash",Rect2(mark-mark_size/2,mark_size),.032,.006,"paint",Color("d7c58c") if boundary == ceili(segment.lanes/2.0) else Color("cdd2c8"))
			for side in [-1,1]:
				var normal := Vector2.RIGHT if vertical else Vector2.DOWN
				var s: float = segment.sidewalk
				if s <= 0: continue
				var c: Vector2 = center + normal * side * (segment.width/2 + s/2)
				var size := Vector2(s,distance) if vertical else Vector2(distance,s)
				var area := Rect2(c-size/2,size)
				var blocked := false
				for other: Dictionary in network.segments:
					if other.id != segment.id and rect(other).grow(.05).intersects(area): blocked = true
				if blocked: continue
				box(parent,"Sidewalk",area,.07,.14,"concrete",Color("999b90"))
				var curb: Vector2 = center + normal*side*(segment.width/2+.1)
				var curb_size := Vector2(.2,distance) if vertical else Vector2(distance,.2)
				box(parent,"Curb",Rect2(curb-curb_size/2,curb_size),.07,.14,"stone",Color("9c9787"))
	for crossing: Dictionary in network.crossings:
		var c := Vector2(crossing.at[0],crossing.at[1])
		if network.segments.any(func(s): return s.get("furniture",false) and (s.id == crossing.vertical or s.id == crossing.horizontal)):
			var host := preload("res://scripts/toolkit/build_host.gd").new()
			host.name = "IntersectionFurniture"
			parent.add_child(host)
			var street := preload("res://scripts/toolkit/local_street.gd").new()
			street.world = host
			street.intersection()
			host.position = Vector3(c.x+48,.14,c.y-40)
		for side in [-1,1]:
			for stripe in range(-3,4):
				var at := c + Vector2(stripe*1.35,side*(crossing.width_z/2+1.6))
				box(parent,"Crosswalk",Rect2(at-Vector2(.42,1.1),Vector2(.84,2.2)),.035,.006,"paint",Color("cdd2c8"))
				at = c + Vector2(side*(crossing.width_x/2+1.6),stripe*1.35)
				box(parent,"Crosswalk",Rect2(at-Vector2(1.1,.42),Vector2(2.2,.84)),.035,.006,"paint",Color("cdd2c8"))

# Rectangle union without coplanar faces at junctions (prevents z-fighting).
static func subtract(area: Rect2, cutter: Rect2) -> Array[Rect2]:
	var overlap := area.intersection(cutter)
	if not overlap.has_area(): return [area]
	var pieces: Array[Rect2] = []
	for piece in [Rect2(area.position,Vector2(overlap.position.x-area.position.x,area.size.y)),Rect2(Vector2(overlap.end.x,area.position.y),Vector2(area.end.x-overlap.end.x,area.size.y)),Rect2(Vector2(overlap.position.x,area.position.y),Vector2(overlap.size.x,overlap.position.y-area.position.y)),Rect2(Vector2(overlap.position.x,overlap.end.y),Vector2(overlap.size.x,area.end.y-overlap.end.y))]:
		if piece.has_area(): pieces.append(piece)
	return pieces

static func walking_strips(segment: Dictionary) -> Array[Rect2]:
	var result: Array[Rect2] = []
	var vertical: bool = segment.a[0] == segment.b[0]
	var road := rect(segment)
	var s := float(segment.sidewalk)
	if s < 1.2: return result
	for side in [-1,1]:
		var area := road
		if vertical:
			area.position.x = road.get_center().x+side*(segment.width/2+s/2)-.6
			area.size.x = 1.2
		else:
			area.position.y = road.get_center().y+side*(segment.width/2+s/2)-.6
			area.size.y = 1.2
		result.append(area)
	return result
