@tool
extends RefCounted
const Roads = preload("res://scripts/toolkit/road_builder.gd")

static func footprint(item: Dictionary, entry: Dictionary) -> Rect2:
	var size: Array = entry.size
	var options: Dictionary = item.get("options",{})
	var w := float(options.get("width",size[0]))
	var d := float(options.get("depth",size[2]))
	var angle := deg_to_rad(float(item.get("rotation",0)))
	var scale := float(item.get("scale",1))
	var extent := Vector2(absf(cos(angle))*w + absf(sin(angle))*d,absf(sin(angle))*w+absf(cos(angle))*d)*scale
	var at: Array = item.get("at",[0,0,0])
	return Rect2(Vector2(at[0],at[2])-extent/2,extent)

static func zone_rect(zone: Dictionary) -> Rect2:
	var r: Array = zone.rect
	return Rect2(r[0],r[1],r[2],r[3])

static func allowed(item: Dictionary, entry: Dictionary, zone: Dictionary, network: Dictionary, occupied: Array, protected: Array) -> String:
	if not zone.get("kind","") in entry.zones: return "Asset not allowed in placement zone"
	var area := footprint(item,entry)
	if not zone_rect(zone).encloses(area): return "Footprint outside placement zone"
	if absf(float(item.at[1])-float(zone.get("y",0))) > .03: return "Object floating or below surface"
	if not zone.get("allow_road",false):
		for segment: Dictionary in network.segments:
			if Roads.rect(segment).intersects(area): return "Blocked carriageway"
	if float(item.at[1]) < 1 and not zone.get("allow_walk_block",false):
		for segment: Dictionary in network.segments:
			if entry.category == "buildings" and Roads.rect(segment,float(segment.sidewalk)).intersects(area): return "Building blocks sidewalk"
			for walkway in Roads.walking_strips(segment):
				if walkway.intersects(area): return "Blocked automatic walking strip"
	for block: Dictionary in protected:
		if zone_rect(block).intersects(area): return "Blocked protected gameplay/walking route: " + str(block.get("id",""))
	for other: Rect2 in occupied:
		if other.grow(.15).intersects(area): return "Object overlaps another placement"
	return ""

static func scatter(rules: Array, zones: Dictionary, assets: Dictionary, network: Dictionary, initial: Array, protected: Array, seed_value: int) -> Dictionary:
	var placements: Array = []
	var errors: Array = []
	var occupied: Array = initial.duplicate()
	var rule_ids := {}
	for rule: Dictionary in rules:
		var id := str(rule.get("id",""))
		if id.is_empty() or rule_ids.has(id) or not zones.has(rule.get("zone","")):
			errors.append({"id":id,"message":"Missing/duplicate scatter id or unknown zone"})
			continue
		rule_ids[id] = true
		var zone: Dictionary = zones[rule.zone]
		var choices: Array = rule.get("assets",[])
		var invalid := choices.is_empty()
		for asset in choices:
			if not assets.has(asset) or not zone.kind in assets[asset].zones or not assets[asset].kind in ["scene","recipe"]: invalid = true
		if invalid:
			errors.append({"id":id,"message":"Unknown/unsupported asset or incompatible placement zone"})
			continue
		var region := zone_rect(zone)
		var count := int(rule.get("count",floori(region.get_area()*float(rule.get("density",.03)))))
		if float(rule.get("scale_min",.95)) <= 0 or float(rule.get("scale_max",1.05)) > 2 or float(rule.get("scale_min",.95)) > float(rule.get("scale_max",1.05)):
			errors.append({"id":id,"message":"Invalid scatter scale range"})
			continue
		if count < 0 or count > 1000:
			errors.append({"id":id,"message":"Scatter count must be 0..1000"})
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value + id.hash()
		var made := 0
		for attempt in range(count*40):
			if made == count: break
			var asset: String = choices[rng.randi_range(0,choices.size()-1)]
			var point := region.position + Vector2(rng.randf(),rng.randf())*region.size
			var anchors: Array = rule.get("anchors",[])
			if not anchors.is_empty():
				var anchor: Array = anchors[rng.randi_range(0,anchors.size()-1)]
				point = Vector2(anchor[0],anchor[1])+Vector2(rng.randfn(),rng.randfn())*float(rule.get("radius",3))
			var item := {"id":id+":"+str(made),"asset":asset,"zone":rule.zone,"at":[point.x,float(zone.get("y",0)),point.y],"rotation":rng.randf_range(float(rule.get("rotation_min",0)),float(rule.get("rotation_max",360))),"scale":rng.randf_range(float(rule.get("scale_min",.95)),float(rule.get("scale_max",1.05))),"options":{"seed":seed_value+attempt}}
			if float(item.scale) <= 0 or float(item.scale) > 2:
				errors.append({"id":id,"message":"Scale must be >0 and <=2"})
				break
			if allowed(item,assets[asset],zone,network,occupied,protected).is_empty():
				placements.append(item)
				occupied.append(footprint(item,assets[asset]))
				made += 1
		if made < count: errors.append({"id":id,"message":"Insufficient free space; requested %d, placed %d" % [count,made]})
	return {"placements":placements,"errors":errors}
