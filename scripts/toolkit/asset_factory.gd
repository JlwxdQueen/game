extends RefCounted
const Shops = preload("res://scripts/toolkit/storefronts.gd")
const Host = preload("res://scripts/toolkit/build_host.gd")
const Builder = preload("res://scripts/district_builder.gd")
const Architecture = preload("res://scripts/street_architecture.gd")
const Street = preload("res://scripts/toolkit/local_street.gd")
const Materials = preload("res://scripts/city_materials.gd")

static func building_size(entry: Dictionary, options: Dictionary) -> Vector3:
	var profile: Resource = load(entry.path)
	var floors := int(options.get("floors", profile.floors))
	return Vector3(float(options.get("width",18)),float(options.get("height",floors*2.8 if options.has("floors") else profile.height)),float(options.get("depth",12)))

static func check(entry: Dictionary, options: Dictionary) -> Array:
	var errors: Array = []
	for key in ["width","height","depth","floors","window_spacing","window_width","cornice","roof_layout","escape_offset","count","seed"]:
		if options.has(key) and (not (options[key] is int or options[key] is float) or not is_finite(float(options[key]))): errors.append("Numeric option required: " + key)
	for key in ["brick_tint","paint","color","shop_color"]:
		if options.has(key) and (not options[key] is String or not Color.html_is_valid(options[key])): errors.append("Invalid HTML color: " + key)
	for key in ["escape","roof","air_conditioners","shutter"]:
		if options.has(key) and not options[key] is bool: errors.append("Boolean option required: " + key)
	if options.has("count") and (int(options.count) < 0 or int(options.count) > 500): errors.append("count must be 0..500")
	if not errors.is_empty(): return errors
	if entry.kind == "scene" and entry.category == "buildings" and (options.has("width") or options.has("depth") or options.has("height") or options.has("floors")):
		errors.append("Fixed building scene: use uniform placement scale instead of profile dimensions")
	if options.has("storefront") and not Shops.TYPES.has(options.storefront): errors.append("Unknown storefront")
	if entry.kind == "profile" or entry.get("recipe","") == "warehouse":
		var size := building_size(entry,options) if entry.kind == "profile" else Vector3(float(options.get("width",18)),float(options.get("height",6)),float(options.get("depth",16)))
		if size.x < 6 or size.x > 60 or size.z < 6 or size.z > 60 or size.y < 2.8 or size.y > 30 or int(options.get("floors",3)) < 1 or int(options.get("floors",3)) > 6:
			errors.append("Building dimensions/floors outside supported bounds")
		if float(options.get("window_spacing",3.8)) < 2 or float(options.get("window_width",1.5)) < .4 or float(options.get("window_width",1.5)) > 2.5:
			errors.append("Invalid window spacing/width")
		if options.has("brick_kind") and not options.brick_kind in ["brick","brick_alt","concrete","stone"]:
			errors.append("Unsupported existing facade material")
	return errors

static func create(parent: Node3D, entry: Dictionary, options: Dictionary = {}) -> Node3D:
	var host := Host.new()
	host.name = str(entry.id).to_pascal_case()
	parent.add_child(host)
	host.set_meta("asset_id",entry.id)
	host.set_meta("toolkit_options",options.duplicate(true))
	var random := RandomNumberGenerator.new()
	random.seed = int(options.get("seed",2003))
	var street := Street.new()
	street.world = host
	street.random = random
	if entry.kind == "profile":
		var profile: Resource = load(entry.path).duplicate(true)
		for key in ["floors","brick_kind","window_width","window_spacing","cornice","roof_layout","escape_offset"]:
			if options.has(key): profile.set(key,options[key])
		if options.has("brick_tint"): profile.brick_tint = Color(options.brick_tint)
		var size := building_size(entry,options)
		profile.height = size.y
		var builder := preload("res://scripts/toolkit/profile_builder.gd").new()
		builder.include_tank = bool(options.get("roof",true))
		builder.world = host
		var building: Node3D = builder.building("CourtyardApartment",Vector2.ZERO,size,profile.brick_tint,profile)
		var architecture := Architecture.new()
		architecture.world = host
		architecture.builder = builder
		if profile.floors > 1:
			architecture.silhouette(building,size,profile.cornice)
			if options.get("escape",true): architecture.escape(building,size,profile)
		if options.get("roof",true): architecture.roof(building,size,profile.roof_layout)
		if options.has("storefront"):
			street.target = building
			var module := Shops.create(street,options.storefront,Vector3(-size.x/2-.12,0,0),-PI/2)
			module.scale.x = minf(1.0,(size.z-1)/9.8)
		elif options.has("shop") and not str(options.shop).is_empty():
			street.target = building
			var shop := street.shopfront(Vector3(-size.x/2-.06,0,0),-PI/2,str(options.shop),Color(options.get("shop_color","415465")),bool(options.get("shutter",false)))
			shop.scale.x = minf(1.0,(size.z-1)/9.8)
		if not options.get("air_conditioners",true):
			for child in building.find_children("*","Node3D",true,false):
				if not is_instance_valid(child): continue
				if str(child.name).begins_with("AirConditioner") or child.scene_file_path.ends_with("roof_hvac.tscn") and child.position.y < size.y/2:
					child.free()
		host.set_meta("body_size",size)
	elif entry.kind == "scene":
		var instance: Node3D = load(entry.path).instantiate()
		if entry.category == "vehicles" and entry.has("model"):
			instance.set("model",int(entry.model))
			instance.set("paint",Color(options.get("paint",entry.get("paint","596761"))))
		if entry.id == "fire_escape": instance.set("floors",int(options.get("floors",3)))
		host.add_child(instance)
	elif entry.kind == "recipe":
		match str(entry.recipe):
			"storefront": Shops.create(street,entry.id,Vector3(0,0,-1.1))
			"yard": preload("res://scripts/toolkit/yard.gd").create(street,entry.id,Vector3(entry.size[0],entry.size[1],entry.size[2]))
			"planting": preload("res://scripts/toolkit/planting.gd").create(street,entry.id)
			"street_finish": preload("res://scripts/toolkit/street_finish.gd").create(host,entry.id,Vector2(entry.size[0],entry.size[2]))
			"warehouse":
				var size := Vector3(float(options.get("width",18)),float(options.get("height",6)),float(options.get("depth",16)))
				var builder := Builder.new()
				builder.world = host
				builder.building("PortWarehouse",Vector2.ZERO,size,Color(options.get("color","777f7b")))
				host.set_meta("body_size",size)
			"trash_cluster": street.trash_cluster(Vector3.ZERO)
			"bench": street.bench(Vector3.ZERO,0)
			"food_cart": street.food_cart(Vector3.ZERO)
			"papers": street.papers(Vector3.ZERO,int(options.get("count",5)),.5)
			"shopfront": street.shopfront(Vector3.ZERO,0,str(options.get("title","FULTON  DELI")),Color(options.get("color","415465")),bool(options.get("shutter",false)))
			"crate", "container":
				var size := Vector3(entry.size[0],entry.size[1],entry.size[2])
				var node: Node3D = host.block("CrateCover" if entry.recipe == "crate" else "Container",size,Vector3.UP*size.y/2,Color(options.get("color","827869")),true)
				Materials.apply(node,"wood" if entry.recipe == "crate" else "metal",Color(options.get("color","827869")))
	return host

static func freeze(node: Node, owner_node: Node) -> void:
	# Procedural _ready scripts have already run in the isolated process. Baking
	# children and removing those scripts prevents duplicate geometry on reload.
	for child in node.get_children(): freeze(child,owner_node)
	node.scene_file_path = ""
	for group in node.get_groups(): node.add_to_group(group,true)
	if node != owner_node: node.owner = owner_node
	if node.get_script() != null: node.set_script(null)

static func pack(root: Node) -> PackedScene:
	freeze(root,root)
	var scene := PackedScene.new()
	if scene.pack(root) != OK: return null
	return scene
