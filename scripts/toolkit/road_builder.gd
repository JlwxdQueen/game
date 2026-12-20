@tool
extends RefCounted
const Curb = preload("res://scripts/toolkit/curb.gd")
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
	node.set_meta("road_part",title)
	Materials.apply(node,kind,tint)
	return node

static func build(parent: Node3D, network: Dictionary, street_seed := 2003) -> void:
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
	# Reserve the edge bands first. At a junction the two pavements share a
	# corner, so both concrete fills must respect the same reserved regions.
	var reserved := painted.duplicate()
	var walks: Array[Rect2] = []
	var junctions: Array[Rect2] = []
	for crossing in network.crossings:
		var size := Vector2(crossing.width_x,crossing.width_z)
		var area := Rect2(Vector2(crossing.at[0],crossing.at[1])-size/2,size)
		if not junctions.has(area): junctions.append(area)
	var arcs: Array[Vector2] = []
	for area in junctions:
		for x in [-1,1]:
			for z in [-1,1]:
				var sign2 := Vector2(x,z)
				var corner := area.get_center()+area.size*sign2*.5
				var sample := corner+sign2*(Curb.RADIUS-.001)
				var arms := 0
				for road in network.segments:
					if road.sidewalk >= Curb.RADIUS and rect(road,road.sidewalk).has_point(sample) and rect(road).intersects(area):
						arms |= 1 if road.a[0] == road.b[0] else 2
				if arms != 3 or arcs.has(corner): continue
				arcs.append(corner)
				var patch := Rect2(corner,sign2*Curb.RADIUS).abs()
				reserved.append(patch)
				box(parent,"Apron",patch,.015,.02,"asphalt",Color.WHITE)
				Curb.run(parent,corner,Vector2(x,0),Vector2(0,z),0,Curb.RADIUS,false,true)
	for segment in network.segments:
		var vertical: bool = segment.a[0] == segment.b[0]
		var axis := Vector2.DOWN if vertical else Vector2.RIGHT
		var normal := Vector2.RIGHT if vertical else Vector2.DOWN
		for area in uncovered(rect(segment),junctions):
			var length := area.size.dot(axis)
			var start := area.get_center()-axis*length/2
			var half := float(segment.width)/2
			var depth := float(segment.sidewalk)
			var trims := {-1:Vector2(0,length),1:Vector2(0,length)}
			for direction: int in [-1,1]:
				var tip := area.get_center()+axis*direction*length/2
				if not junctions.any(func(j): return j.has_point(tip+axis*direction*.01)): continue
				var forward: Vector2 = -axis*direction
				if length >= 8:
					crosswalk(parent,tip,forward,normal,half)
				if depth <= 0: continue
				for side: int in [-1,1]:
					var n: Vector2 = normal*side
					var corner := tip+n*half
					var skip := Curb.RADIUS if arcs.has(corner) else 0.0
					if length >= 8 and depth >= .9:
						if skip == 0: Curb.run(parent,corner,forward,n,.9,Curb.WIDTH)
						Curb.run(parent,corner+forward*.9,forward,n,2.8,.9,true)
						reserved.append(Rect2(corner,forward*3.7+n*.9).abs())
						skip = 3.7
					if direction == -1: trims[side].x = skip
					else: trims[side].y = length-skip
					if length >= 12 and side == direction:
						Curb.grate(parent,corner+forward*4.6-n*.26,axis,normal,.025)
			var key := absi(hash([street_seed,segment.id,start]))
			preload("res://scripts/toolkit/street_finish.gd").wear(parent,start,axis,normal,length,half,depth,key)
			if length > 16:
				box(parent,"Manhole",Rect2(start+axis*length*.43+normal*.83-Vector2.ONE*.42,Vector2.ONE*.84),.03,.006,"manhole",Color.WHITE)
			for distance in range(5, floori(length)-4,8):
				for boundary in range(1,int(segment.lanes)):
					var offset: float = -half+boundary*segment.width/segment.lanes
					var mark := start+axis*distance+normal*offset
					var size := axis*1.8+normal*.13
					box(parent,"LaneDash",Rect2(mark-size/2,size),.032,.006,"paint",Color("d7c58c") if boundary == ceili(segment.lanes/2.0) else Color("cdd2c8"))
			if depth <= 0: continue
			for side in [-1,1]:
				var n: Vector2 = normal*side
				var edge := start+n*half
				walks.append(Rect2(edge,axis*length+n*depth).abs())
				var lo: float = trims[side].x
				var hi: float = trims[side].y
				var width := minf(depth,Curb.WIDTH)
				if hi > lo:
					Curb.run(parent,edge+axis*lo,axis,n,hi-lo,width)
					reserved.append(Rect2(edge+axis*lo,axis*(hi-lo)+n*width).abs())
	for area in junctions:
		close_unused_edges(parent,area,network.segments,walks,reserved)
	for walk in walks:
		for piece in uncovered(walk,reserved):
			box(parent,"Sidewalk",piece,.07,.14,"concrete",Color.WHITE)
			reserved.append(piece)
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

# T-junctions and right-angle turns still need the pavement on the
# untravelled sides of the central asphalt rectangle.
static func close_unused_edges(parent: Node3D, area: Rect2, segments: Array, walks: Array, reserved: Array) -> void:
	var depths := {}
	for normal in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		var probe: Vector2 = area.get_center()+normal*(area.size*.5+Vector2.ONE*.002)
		var depth := 0.0
		for road in segments:
			var surface := rect(road)
			if surface.has_point(probe):
				depth = 0.0
				break
			if surface.has_point(area.get_center()) and (road.a[0] == road.b[0]) == (normal.x != 0):
				depth = maxf(depth,road.sidewalk)
		depths[normal] = depth
	for normal: Vector2 in depths:
		var depth: float = depths[normal]
		if depth <= 0: continue
		var axis := Vector2(absf(normal.y),absf(normal.x))
		var start := area.get_center()+(normal-axis)*area.size*.5
		var span := axis.dot(area.size)
		var width := minf(depth,Curb.WIDTH)
		Curb.run(parent,start,axis,normal,span,width)
		reserved.append(Rect2(start,axis*span+normal*width).abs())
		walks.append(Rect2(start-axis*depths[-axis],axis*(span+depths[-axis]+depths[axis])+normal*depth).abs())

static func uncovered(area: Rect2, blockers: Array) -> Array[Rect2]:
	var pieces: Array[Rect2] = [area]
	for block in blockers:
		if not area.intersects(block): continue
		var next: Array[Rect2] = []
		for part in pieces: next.append_array(subtract(part,block))
		pieces = next
	return pieces

static func crosswalk(parent: Node3D, tip: Vector2, forward: Vector2, normal: Vector2, half: float) -> void:
	var count := maxi(3,roundi((2*half-.8)/1.2))
	var pitch := (2*half-.8)/count
	var size := forward.abs()*2.2+normal*pitch*.54
	for i in count:
		var at := tip+forward*2.3+normal*((i+.5)*pitch-half+.4)
		box(parent,"Crosswalk",Rect2(at-size/2,size),.032,.006,"paint",Color("c4c2b6"))
	var right := Vector2(-forward.y,forward.x)
	size = forward.abs()*.32+normal*(half-.4)
	box(parent,"StopLine",Rect2(tip+forward*4+right*half*.5-size/2,size),.032,.006,"paint",Color("c4c2b6"))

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
