extends RefCounted
const Library = preload("res://scripts/toolkit/asset_library.gd")
const Roads = preload("res://scripts/toolkit/road_builder.gd")
const Traffic = preload("res://scripts/toolkit/traffic_builder.gd")
const Placement = preload("res://scripts/toolkit/placement.gd")
const Factory = preload("res://scripts/toolkit/asset_factory.gd")
const Export = preload("res://scripts/toolkit/scene_export.gd")

static func numbers(value: Variant, count: int) -> bool:
	return value is Array and value.size() == count and value.all(func(v): return (v is int or v is float) and is_finite(float(v)))

static func schema(data: Variant) -> Array:
	var errors: Array = []
	if not data is Dictionary: return [{"message":"Config must be a JSON object"}]
	for key in ["roads","placements","lots","scatter","protected","manual"]:
		if data.has(key) and (not data[key] is Array or not data[key].all(func(v): return v is Dictionary)):
			errors.append({"message":key+" must be an array of objects"})
	if data.has("zones") and not data.zones is Dictionary: errors.append({"message":"zones must be an object"})
	if data.has("bounds") and (not numbers(data.bounds,4) or data.bounds[2] <= 0 or data.bounds[3] <= 0): errors.append({"message":"bounds must be [x,z,width,depth] with positive size"})
	if data.has("seed") and not (data.seed is float or data.seed is int): errors.append({"message":"seed must be numeric"})
	if data.has("budgets") and (not data.budgets is Dictionary or not data.budgets.values().all(func(v): return (v is float or v is int) and v > 0)): errors.append({"message":"budgets must contain positive numbers"})
	if not errors.is_empty(): return errors
	for road in data.get("roads",[]):
		if not road.get("points",null) is Array or not road.points.all(func(v): return numbers(v,2)):
			errors.append({"id":road.get("id",""),"message":"Road points must be numeric [x,z]"})
		for key in ["width","lanes","sidewalk"]:
			if road.has(key) and not (road[key] is int or road[key] is float): errors.append({"id":road.get("id",""),"message":"Road parameter must be numeric: "+key})
	for id in data.get("zones",{}):
		var zone = data.zones[id]
		if not zone is Dictionary or not numbers(zone.get("rect",null),4) or zone.rect[2] <= 0 or zone.rect[3] <= 0 or not zone.get("kind",null) is String:
			errors.append({"id":id,"message":"Zone requires kind and positive numeric rect"})
		elif zone.has("y") and not (zone.y is float or zone.y is int): errors.append({"id":id,"message":"Zone y must be numeric"})
	for item in data.get("placements",[])+data.get("lots",[])+data.get("manual",[]):
		if not numbers(item.get("at",null),3) or not item.get("options",{}) is Dictionary:
			errors.append({"id":item.get("id",""),"message":"Placement requires numeric [x,y,z] and options object"})
		for key in ["rotation","scale"]:
			if item.has(key) and (not (item[key] is float or item[key] is int) or not is_finite(float(item[key])) or (key == "scale" and (item[key] <= 0 or item[key] > 2))): errors.append({"id":item.get("id",""),"message":"Invalid placement "+key})
	for rule in data.get("scatter",[]):
		if not rule.get("assets",[]) is Array or not rule.get("anchors",[]) is Array or not rule.get("anchors",[]).all(func(v): return numbers(v,2)):
			errors.append({"id":rule.get("id",""),"message":"Scatter assets/anchors must be arrays; anchors numeric [x,z]"})
		for key in ["count","density","radius","rotation_min","rotation_max","scale_min","scale_max"]:
			if rule.has(key) and (not (rule[key] is float or rule[key] is int) or not is_finite(float(rule[key]))): errors.append({"id":rule.get("id",""),"message":"Scatter parameter must be numeric: "+key})
	for item in data.get("protected",[]):
		if not numbers(item.get("rect",null),4): errors.append({"id":item.get("id",""),"message":"Protected route requires rect"})
	if not data.get("traffic",{}) is Dictionary: errors.append({"message":"traffic must be an object"})
	else:
		for key in ["parking","routes"]:
			if not data.get("traffic",{}).get(key,[]) is Array or not data.get("traffic",{}).get(key,[]).all(func(v): return v is Dictionary): errors.append({"message":"traffic."+key+" must be an array of objects"})
		if not errors.is_empty(): return errors
		for space in data.get("traffic",{}).get("parking",[]):
			if space is Dictionary and not numbers(space.get("at",null),3): errors.append({"id":space.get("id",""),"message":"Parking requires numeric at [x,y,z]"})
	return errors

static func plan(data: Variant) -> Dictionary:
	var errors := schema(data)
	if not errors.is_empty(): return {"ok":false,"errors":errors}
	var library := Library.new()
	library.scan()
	for error in library.errors: errors.append({"message":error})
	var profile := {}
	if data.has("profile"):
		var path := "res://resources/toolkit/districts/"+str(data.profile)+".json"
		if not FileAccess.file_exists(path) or ".." in str(data.profile):
			return {"ok":false,"errors":[{"message":"Unknown district profile"}]}
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not parsed is Dictionary or not parsed.get("buildings",null) is Array or not parsed.get("props",null) is Array:
			return {"ok":false,"errors":[{"message":"Invalid district profile: expected buildings/props arrays"}]}
		for id in parsed.buildings+parsed.props:
			if not id is String or not library.entries.has(id): return {"ok":false,"errors":[{"message":"Unknown asset in district profile: "+str(id)}]}
		if not (parsed.get("density",.03) is float or parsed.get("density",.03) is int): return {"ok":false,"errors":[{"message":"Profile density must be numeric"}]}
		profile = parsed
	var network := Roads.plan(data.get("roads",[]))
	errors.append_array(network.errors)
	var traffic := Traffic.plan(network,data.get("traffic",{}))
	errors.append_array(traffic.errors)
	var items: Array = data.get("placements",[]).duplicate(true)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(data.get("seed",2003))
	for lot: Dictionary in data.get("lots",[]):
		var item := lot.duplicate(true)
		var choices: Array = profile.get("buildings",[])
		if choices.is_empty() and not item.has("asset"):
			errors.append({"id":item.get("id",""),"message":"Lot requires asset or district building choices"})
			continue
		if not item.has("asset"): item.asset = choices[rng.randi_range(0,choices.size()-1)]
		items.append(item)
	for space: Dictionary in traffic.parking:
		if space.has("asset"):
			var item := space.duplicate(true)
			items.append(item)
	var ids := {}
	var occupied: Array = []
	var excluded: Array = []
	for manual in data.get("manual",[]): excluded.append(str(manual.get("id","")))
	items = items.filter(func(item): return not excluded.has(str(item.get("id",""))))
	var kept: Array = []
	for item: Dictionary in items + data.get("manual",[]):
		var id := str(item.get("id",""))
		if id.is_empty() or ids.has(id):
			errors.append({"id":id,"message":"Missing/duplicate placement id"})
			continue
		ids[id] = true
		if not library.entries.has(item.get("asset","")):
			errors.append({"id":id,"at":item.get("at",[]),"message":"Unknown asset"})
			continue
		var entry: Dictionary = library.entries[item.asset]
		if not entry.kind in ["profile","scene","recipe"]:
			errors.append({"id":id,"message":"Non-placeable asset kind"})
			continue
		if not data.get("zones",{}).has(item.get("zone","")):
			errors.append({"id":id,"message":"Unknown placement zone"})
			continue
		var parameter_errors := Factory.check(entry,item.get("options",{}))
		for message in parameter_errors: errors.append({"id":id,"at":item.at,"message":message})
		if not parameter_errors.is_empty(): continue
		var message := Placement.allowed(item,entry,data.zones[item.zone],network,occupied,data.get("protected",[]))
		if not message.is_empty(): errors.append({"id":id,"at":item.at,"message":message})
		occupied.append(Placement.footprint(item,entry))
		if not data.get("manual",[]).has(item): kept.append(item)
	var scatter_rules: Array = data.get("scatter",[]).duplicate(true)
	if not data.has("scatter"):
		for zone_id in data.get("zones",{}):
			var zone: Dictionary = data.zones[zone_id]
			var choices: Array = profile.get("props",[]).filter(func(id): return library.entries.has(id) and zone.kind in library.entries[id].zones)
			if not choices.is_empty(): scatter_rules.append({"id":"profile_"+str(zone_id),"zone":zone_id,"assets":choices,"density":profile.get("density",.03)})
	var scatter := Placement.scatter(scatter_rules,data.get("zones",{}),library.entries,network,occupied,data.get("protected",[]),int(data.get("seed",2003)))
	errors.append_array(scatter.errors)
	for item in scatter.placements:
		if ids.has(item.id): errors.append({"id":item.id,"message":"Scatter id collides with authored placement"})
		if not excluded.has(item.id): kept.append(item)
	var max_objects := int(data.get("budgets",{}).get("placements",600))
	if kept.size() > max_objects: errors.append({"message":"Placement budget exceeded","count":kept.size(),"limit":max_objects})
	return {"ok":errors.is_empty(),"errors":errors,"network":network,"traffic":traffic,"placements":kept,"seed":int(data.get("seed",2003)),"profile":data.get("profile","custom")}

static func build(parent: Node, data: Dictionary, description: Dictionary) -> Node3D:
	var scene := Export.skeleton(parent)
	scene.set_meta("toolkit_config",data.duplicate(true))
	scene.set_meta("traffic_graph",description.traffic)
	var generated: Node3D = scene.get_node("Generated")
	var bounds: Array = data.get("bounds",[-64,-64,128,128])
	Roads.box(generated,"Ground",Rect2(bounds[0],bounds[1],bounds[2],bounds[3]),-.3,.6,"concrete",Color("777c79"),true)
	Roads.build(generated,description.network,description.seed)
	var library := Library.new()
	library.scan()
	for item: Dictionary in description.placements:
		var node := Factory.create(generated,library.entries[item.asset],item.get("options",{}))
		node.name = str(item.id).validate_node_name()
		node.position = Vector3(item.at[0],item.at[1],item.at[2])
		node.rotation.y = deg_to_rad(float(item.get("rotation",0)))
		node.scale = Vector3.ONE*float(item.get("scale",1))
		node.set_meta("placement",item.duplicate(true))
		preload("res://scripts/toolkit/street_finish.gd").ground_asset(node,library.entries[item.asset],data.zones[item.zone])
	if data.get("preview_environment",true):
		preload("res://scripts/presentation/city_environment.gd").build(scene)
		var camera := Camera3D.new()
		camera.name = "PreviewCamera"
		scene.add_child(camera)
		var focus: Array = data.get("preview_focus",[0,0,0])
		var target := Vector3(focus[0],focus[1],focus[2])
		camera.position = target+Vector3(0,26,18)
		camera.fov = 49
		camera.far = 250
		camera.look_at(target)
		camera.current = true
	return scene

static func manual_from_file(path: String) -> Array:
	var result: Array = []
	if not FileAccess.file_exists(path): return result
	var packed: Resource = ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
	if not packed is PackedScene: return result
	var root: Node = packed.instantiate()
	if root.get_meta("toolkit_scene",0) == 1:
		var manual: Node = root.get_node_or_null("Manual")
		if manual:
			for child in manual.get_children():
				if not child.has_meta("placement"): continue
				var item: Dictionary = child.get_meta("placement").duplicate(true)
				item.at = [child.position.x,child.position.y,child.position.z]
				item.rotation = rad_to_deg(child.rotation.y)
				item.scale = child.scale.x
				result.append(item)
	root.free()
	return result
