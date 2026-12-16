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
	if not errors.is_empty(): return errors
	for road in data.get("roads",[]):
		if not road.get("points",null) is Array or not road.points.all(func(v): return numbers(v,2)):
			errors.append({"id":road.get("id",""),"message":"Road points must be numeric [x,z]"})
	for id in data.get("zones",{}):
		var zone = data.zones[id]
		if not zone is Dictionary or not numbers(zone.get("rect",null),4) or zone.rect[2] <= 0 or zone.rect[3] <= 0 or not zone.get("kind",null) is String:
			errors.append({"id":id,"message":"Zone requires kind and positive numeric rect"})
	for item in data.get("placements",[])+data.get("lots",[])+data.get("manual",[]):
		if not numbers(item.get("at",null),3) or not item.get("options",{}) is Dictionary:
			errors.append({"id":item.get("id",""),"message":"Placement requires numeric [x,y,z] and options object"})
	for item in data.get("protected",[]):
		if not numbers(item.get("rect",null),4): errors.append({"id":item.get("id",""),"message":"Protected route requires rect"})
	if not data.get("traffic",{}) is Dictionary: errors.append({"message":"traffic must be an object"})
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
		profile = JSON.parse_string(FileAccess.get_file_as_string(path))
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
		var message := Placement.allowed(item,entry,data.zones[item.zone],network,occupied,data.get("protected",[]))
		if not message.is_empty(): errors.append({"id":id,"at":item.at,"message":message})
		occupied.append(Placement.footprint(item,entry))
		if not data.get("manual",[]).has(item): kept.append(item)
	var scatter := Placement.scatter(data.get("scatter",[]),data.get("zones",{}),library.entries,network,occupied,data.get("protected",[]),int(data.get("seed",2003)))
	errors.append_array(scatter.errors)
	for item in scatter.placements:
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
	Roads.build(generated,description.network)
	var library := Library.new()
	library.scan()
	for item: Dictionary in description.placements:
		var node := Factory.create(generated,library.entries[item.asset],item.get("options",{}))
		node.name = str(item.id).validate_node_name()
		node.position = Vector3(item.at[0],item.at[1],item.at[2])
		node.rotation.y = deg_to_rad(float(item.get("rotation",0)))
		node.scale = Vector3.ONE*float(item.get("scale",1))
		node.set_meta("placement",item.duplicate(true))
	if data.get("preview_environment",true):
		preload("res://scripts/presentation/city_environment.gd").build(scene)
		var camera := Camera3D.new()
		camera.name = "PreviewCamera"
		scene.add_child(camera)
		camera.position = Vector3(0,26,18)
		camera.fov = 49
		camera.far = 250
		camera.look_at(Vector3.ZERO)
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
