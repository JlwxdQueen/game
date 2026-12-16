extends RefCounted

# One authored street: x=-48, z=0..78; crossroads at z=40; home courtyard to its east.
# Small details are visual; the big props and parked cars have simple collision volumes.
const Materials = preload("res://scripts/city_materials.gd")
var world: Node3D
var random := RandomNumberGenerator.new()

func build(parent: Node3D) -> void:
	world = parent
	random.seed = 2003
	shopfront(Vector3(-60.95, 0, 9), PI / 2, "FULTON  DELI", Color("3e5b50"), false)
	shopfront(Vector3(-60.95, 0, 23), PI / 2, "RECORDS  •  TAPES", Color("6c443a"), true)
	shopfront(Vector3(-36.05, 0, 4), -PI / 2, "COIN  LAUNDRY", Color("4e656a"), false)
	shopfront(Vector3(-36.05, 0, 23), -PI / 2, "PAWN  •  CASH", Color("7a6a40"), true)
	shopfront(Vector3(-60.95, 0, 55.0), PI / 2, "LIQUOR  STORE", Color("415465"), false)
	var pizza := shopfront(Vector3(-60.95, 0, 66.0), PI / 2, "FULTON  PIZZA", Color("75483c"), false)
	pizza.scale.x = 0.8
	var barber := shopfront(Vector3(-18.05, 0, 62.5), -PI / 2, "BARBER  SHOP", Color("66574d"), false)
	barber.scale.x = 0.72
	facade_character()
	intersection()
	curb_life()
	courtyard()
	road_wear()
	finishing_details()
	period_details()
	shop_clusters()

func root_at(at: Vector3, angle: float = 0.0, building: Node3D = null) -> Node3D:
	var root := Node3D.new()
	root.name = "ReferenceStreetDetail"
	world.add_child(root)
	root.position = at
	root.rotation.y = angle
	if building != null:
		root.reparent(building, true)
	else:
		root.add_to_group("street_decoration_root")
	return root

func box(parent: Node3D, size: Vector3, at: Vector3, tint: String, kind: String = "plain", solid: bool = false) -> Node3D:
	var node: Node3D = world.block("StreetProp", size, Vector3.ZERO, Color(tint), solid)
	node.reparent(parent, false)
	node.position = at
	var surface := "stone" if kind == "concrete" else kind
	if surface == "plain" and size.y > 0.4 and maxf(size.x, size.z) > 0.4:
		surface = "wood" if Color(tint).r > Color(tint).g * 1.1 else "metal"
	Materials.apply(node, surface, Color(tint))
	return node

func cylinder(parent: Node3D, at: Vector3, radius: float, height: float, tint: String, top: float = -1.0) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.radial_segments = 8
	shape.top_radius = radius if top < 0 else top
	shape.bottom_radius = radius
	shape.height = height
	mesh.mesh = shape
	mesh.position = at
	mesh.material_override = Materials.get_material("plain", Color(tint))
	parent.add_child(mesh)
	return mesh

func text(parent: Node3D, at: Vector3, words: String, size: float, tint: String) -> void:
	var label := Label3D.new()
	label.position = at
	label.text = words
	label.font_size = 48
	label.pixel_size = size / 48.0
	label.modulate = Color(tint)
	label.outline_size = 0
	parent.add_child(label)

func decal(parent: Node3D, at: Vector3, size: Vector2, filename: String, floor_plane: bool = false) -> void:
	var mesh := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	mesh.mesh = quad
	mesh.position = at
	if floor_plane:
		mesh.rotation.x = -PI / 2
	var material := StandardMaterial3D.new()
	material.albedo_texture = load("res://assets/textures/" + filename + ".png")
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 1.0
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)

func building_near(at: Vector3) -> Node3D:
	var nearest: Node3D
	var distance := INF
	for candidate in world.get_tree().get_nodes_in_group("map_building"):
		var d: float = candidate.global_position.distance_squared_to(at)
		if d < distance:
			distance = d
			nearest = candidate
	return nearest

func shopfront(at: Vector3, angle: float, title: String, color: Color, shutter: bool) -> Node3D:
	var root := root_at(at, angle, building_near(at))
	box(root, Vector3(9.8, 2.8, 0.22), Vector3(0, 1.4, 0.05), "626860", "concrete")
	box(root, Vector3(5.5, 2.1, 0.1), Vector3(-1.3, 1.3, 0.22), "344846", "metal")
	Materials.panel(root, Vector3(-1.3, 1.3, 0.28), Vector2(5.5, 2.1), "shutter" if shutter else ("liquor" if title.begins_with("LIQUOR") else ("pizza" if "PIZZA" in title else ("barber" if title.begins_with("BARBER") else "shopfront"))))
	box(root, Vector3(1.5, 2.4, 0.14), Vector3(3.0, 1.2, 0.25), "283c3b", "metal")
	Materials.panel(root, Vector3(3.0, 1.2, 0.33), Vector2(1.5, 2.4), "door")
	box(root, Vector3(0.06, 1.1, 0.1), Vector3(3.5, 1.2, 0.35), "a49a7b", "metal")
	for x in [-4.6, 1.7, 4.5]:
		box(root, Vector3(0.2, 2.8, 0.3), Vector3(x, 1.4, 0.25), "a2a08e", "concrete")
	box(root, Vector3(9.6, 0.75, 0.22), Vector3(0, 3.0, 0.28), color.to_html(false), "metal")
	if title == "FULTON  DELI" or title.begins_with("RECORDS"):
		Materials.panel(root, Vector3(0, 3.0, 0.405), Vector2(9.6, 0.75), "sign_deli" if title.begins_with("FULTON") else "sign_records")
	else:
		text(root, Vector3(0, 3.0, 0.405), title, 0.42, "c3b99e")
	if not shutter:
		var awning := box(root, Vector3(9.8, 0.12, 1.55), Vector3(0, 2.7, 0.95), color.to_html(false), "awning_blue" if title.begins_with("COIN") or title.begins_with("LIQUOR") else ("awning_red" if "PIZZA" in title or title.begins_with("BARBER") else "awning"))
		awning.rotation.x = 0.14
		text(root, Vector3(-2, 1.8, 0.3), "OPEN", 0.27, "b7a16b")
	else:
		decal(root, Vector3(-1.3, 1.3, 0.285), Vector2(3.5, 1.7), "street_tag")
	decal(root, Vector3(0, 0.8, 0.39), Vector2(9.6, 1.6), "wall_grime")
	for i in 3:
		poster(root, Vector3(4.0, 0.65 + i * 0.58, 0.42), "LIVE\nFRI  10" if i % 2 == 0 else "ROOM\nFOR RENT", i)

	preload("res://scripts/contact_shadows.gd").stamp(root, Vector3(0, 0.102, 0.9), Vector2(9.4, 2.4), 0.15)
	return root

func poster(parent: Node3D, at: Vector3, title: String, variant: int) -> void:
	box(parent, Vector3(0.55, 0.46, 0.012), at, "b6ad8c" if variant % 2 == 0 else "897362", "adverts" if variant % 2 == 0 else "paper")
	text(parent, at + Vector3(0, 0, 0.013), title, 0.1, "343b37")

func facade_character() -> void:
	# Individual flank details on the street-facing sides, parented for camera fading.
	for config in [Vector3(-60.9, 0, 16), Vector3(-36.1, 0, 14), Vector3(-60.9, 0, 60)]:
		var building := building_near(config)
		var roof_y := building.global_position.y * 2.0
		var root := root_at(config, PI / 2 if config.x < -50 else -PI / 2, building)
		decal(root, Vector3(0, 1.3, 0.15), Vector2(10, 2.6), "wall_grime")
		box(root, Vector3(0.2, 7.5, 0.25), Vector3(-5.4, 3.75, 0.2), "595d53", "metal")
		# Roof service structures now belong to their individual parcel profiles.

func intersection() -> void:
	for at in [Vector3(-57.4, 0, 30.5), Vector3(-38.5, 0, 49.5)]:
		var root := root_at(at)
		box(root, Vector3(0.16, 5.2, 0.16), Vector3(0, 2.6, 0), "4d5955")
		box(root, Vector3(2.0, 0.12, 0.12), Vector3(0.9, 5.15, 0), "4d5955")
		box(root, Vector3(0.55, 1.4, 0.5), Vector3(1.7, 4.7, 0), "8c794b")
		for i in 3:
			cylinder(root, Vector3(1.7, 5.1 - i * 0.4, 0.29), 0.16, 0.06, "9b583e" if i == 0 else "263d37").rotation.x = PI / 2
		box(root, Vector3(2.2, 0.4, 0.07), Vector3(0.5, 3.2, 0.2), "3f5950")
		text(root, Vector3(0.5, 3.2, 0.25), "FULTON ST", 0.18, "c9c7ab")
	var kiosk := root_at(Vector3(-58, 0, 33))
	for i in 3:
		var x := (i - 1) * 0.8
		box(kiosk, Vector3(0.6, 1.1, 0.55), Vector3(x, 0.55, 0), ["73554a", "747966", "536974"][i], "metal", true)
		box(kiosk, Vector3(0.45, 0.45, 0.06), Vector3(x, 0.78, 0.3), "a5a18e")
		text(kiosk, Vector3(x, 0.8, 0.34), "DAILY\nNEWS", 0.11, "303938")
	var phone := root_at(Vector3(-38.1, 0, 29), -PI / 2)
	box(phone, Vector3(1.0, 2.4, 0.7), Vector3(0, 1.2, 0), "788782", "metal", true)
	box(phone, Vector3(0.78, 1.8, 0.1), Vector3(0, 1.1, 0.39), "344b4d")
	box(phone, Vector3(0.5, 0.8, 0.15), Vector3(0, 1.3, 0.48), "949c95", "metal")
	box(phone, Vector3(0.1, 0.55, 0.1), Vector3(-0.2, 1.3, 0.59), "273b3c")
	text(phone, Vector3(0, 2.21, 0.39), "PHONE", 0.17, "d0c9ad")

func curb_life() -> void:
	for at in [Vector3(-56.5, 0, 26), Vector3(-39.6, 0, 32)]:
		var root := root_at(at)
		cylinder(root, Vector3(0, 0.45, 0), 0.22, 0.8, "865b45")
		cylinder(root, Vector3(0, 0.9, 0), 0.3, 0.18, "9d7251", 0.05)
		box(root, Vector3(0.75, 0.18, 0.22), Vector3(0, 0.55, 0), "865b45")
	for at in [Vector3(-58.5, 0, 3), Vector3(-38.1, 0, 16), Vector3(-59.2, 0, 65)]:
		trash_cluster(at)
	bench(Vector3(-58.6, 0, 57), PI / 2)
	parked_car(Vector3(-53.4, 0, 19), Color("596761"), 0)
	parked_car(Vector3(-53.4, 0, 59), Color("775b50"), 2)
	parked_car(Vector3(-42.4, 0, 5), Color("465766"), 1, PI)
	parked_car(Vector3(-42.4, 0, 24), Color("b0aa94"), 3, PI)
	parked_car(Vector3(-53.4, 0, 67), Color("714a45"), 1)
	food_cart(Vector3(-58.0, 0, 46))
	var root := root_at(Vector3(-38.0, 0, 25), -PI / 2)
	box(root, Vector3(0.9, 1.9, 0.8), Vector3(0, 0.95, 0), "775443", "metal", true)
	box(root, Vector3(0.65, 1.3, 0.05), Vector3(0, 1.0, 0.43), "404d4b", "glass")
	text(root, Vector3(0, 1.65, 0.47), "COLA", 0.17, "d3b88a")

func trash_cluster(at: Vector3) -> void:
	var root := root_at(at)
	preload("res://scripts/contact_shadows.gd").stamp(root, Vector3(0, 0.102, 0), Vector2(2.5, 2.0), 0.28)
	for i in 5:
		var mesh := MeshInstance3D.new()
		var bag := SphereMesh.new()
		bag.radial_segments = 8
		bag.rings = 4
		bag.radius = 0.4
		bag.height = 0.8
		mesh.mesh = bag
		mesh.position = Vector3(random.randf_range(-0.7, 0.7), 0.35, random.randf_range(-0.6, 0.6))
		mesh.scale = Vector3(1.0, 0.8, 1.2)
		mesh.material_override = Materials.get_material("bag", Color("333d38") if i % 2 == 0 else Color("454a3e"))
		root.add_child(mesh)
		box(root, Vector3(0.1, 0.13, 0.1), mesh.position + Vector3(0, 0.33, 0), "3a4236")
	box(root, Vector3(0.7, 0.6, 0.65), Vector3(0.8, 0.3, 0.2), "9b8661", "cardboard")
	box(root, Vector3(0.6, 0.04, 0.8), Vector3(1, 0.08, -0.5), "8c7958", "wood")
	papers(at, 12, 2.0)

func bench(at: Vector3, angle: float) -> void:
	var root := root_at(at, angle)
	for x in [-0.8, 0.8]:
		box(root, Vector3(0.1, 0.55, 0.65), Vector3(x, 0.27, 0), "3c4842")
	for i in 4:
		box(root, Vector3(2.1, 0.09, 0.13), Vector3(0, 0.58, -0.25 + i * 0.17), "82745b")
		box(root, Vector3(2.1, 0.13, 0.08), Vector3(0, 0.72 + i * 0.16, -0.35), "82745b")

func parked_car(at: Vector3, color: Color, model: int = 0, angle: float = 0.0) -> void:
	var car := preload("res://scenes/props/parked_vehicle.tscn").instantiate() as Node3D
	car.model = model
	car.paint = color
	world.add_child(car)
	car.position = at
	car.rotation.y = angle

func food_cart(at: Vector3) -> void:
	var root := root_at(at)
	box(root, Vector3(1.4, 1.0, 0.8), Vector3(0, 0.75, 0), "8f9286", "metal", true)
	for x in [-0.5, 0.5]:
		var wheel := cylinder(root, Vector3(x, 0.25, 0), 0.24, 0.13, "333d38")
		wheel.rotation.z = PI / 2
	box(root, Vector3(0.06, 1.6, 0.06), Vector3(0, 1.8, 0), "656f67")
	cylinder(root, Vector3(0, 2.7, 0), 1.6, 0.55, "8b6a43", 0.1)
	box(root, Vector3(1.1, 0.35, 0.04), Vector3(0, 0.9, 0.43), "66735c")
	text(root, Vector3(0, 0.9, 0.46), "HOT DOGS", 0.14, "d8c99e")

func courtyard() -> void:
	var root := root_at(Vector3(-22.5, 0, 70.0))
	box(root, Vector3(10, 1.0, 0.4), Vector3(0, 0.5, 0), "7d7967", "brick", true)
	for i in 6:
		box(root, Vector3(0.08, 1.4, 0.08), Vector3(-5 + i * 2, 1.7, 0), "4c5c53")
	for y in [1.1, 2.35]:
		box(root, Vector3(10, 0.06, 0.06), Vector3(0, y, 0), "4c5c53")
	# Sparse diagonal wires suggest mesh without tiny collision geometry.
	for i in 20:
		var wire := box(root, Vector3(0.025, 1.5, 0.025), Vector3(-4.8 + i * 0.5, 1.7, 0), "4c5c53")
		wire.rotation.z = 0.3
	var dumpster := root_at(Vector3(-20.3, 0, 66.0))
	box(dumpster, Vector3(2.2, 1.5, 1.2), Vector3(0, 0.85, 0), "4c6151", "dumpster", true)
	box(dumpster, Vector3(2.35, 0.13, 1.3), Vector3(0, 1.65, 0), "343e35")
	text(dumpster, Vector3(0, 1.0, 0.63), "NO DUMPING", 0.17, "b5af85")
	trash_cluster(Vector3(-20.5, 0, 59.0))
	for i in 3:
		var pallet := root_at(Vector3(-25 + i * 1.3, 0, 68.5), 0.08 * i)
		for j in 5:
			box(pallet, Vector3(1.1, 0.1, 0.15), Vector3(0, 0.17, -0.45 + j * 0.22), "897759")
		box(pallet, Vector3(0.8, 0.7, 0.7), Vector3(0, 0.55, 0), "9e8a65", "cardboard")
	bench(Vector3(-24, 0, 57.3), 0)
	papers(Vector3(-28, 0, 63), 28, 6)
	var wall := root_at(Vector3(-18.05, 0, 62), -PI / 2, building_near(Vector3(-14, 0, 62)))
	decal(wall, Vector3(0, 1.0, 0.07), Vector2(10, 2.0), "wall_grime")
	decal(wall, Vector3(0, 1.8, 0.1), Vector2(4.0, 1.8), "street_tag")
	# Cable across the courtyard and restrained laundry silhouettes.
	box(wall, Vector3(0.04, 0.04, 17), Vector3(0, 4.2, 8.5), "41483e")
	for i in 4:
		box(wall, Vector3(0.08, 0.85, 0.65), Vector3(0, 3.8, 3.5 + i * 2.2), "8b9380" if i % 2 == 0 else "a59b85")

func papers(at: Vector3, count: int, spread: float) -> void:
	var root := root_at(at)
	for i in count:
		var paper := box(root, Vector3(random.randf_range(0.15, 0.4), 0.005, random.randf_range(0.16, 0.5)), Vector3(random.randf_range(-spread, spread), 0.085, random.randf_range(-spread * 0.5, spread * 0.5)), "b0ab93" if i % 3 else "787d6b", "paper")
		paper.rotation.y = random.randf_range(-PI, PI)
		box(root, Vector3(0.15, 0.006, 0.02), paper.position + Vector3(0, 0.005, 0), "666c5f")

func road_wear() -> void:
	papers(Vector3(-55.7, 0, 35), 16, 1.3)


func cable(parent: Node3D, a: Vector3, b: Vector3) -> void:
	var midpoint := (a + b) * 0.5
	var wire := box(parent, Vector3(0.025, 0.025, a.distance_to(b)), midpoint, "343f3b")
	wire.look_at(parent.to_global(b), Vector3.UP)

func finishing_details() -> void:
	# Cables sag above the roadway; nothing hangs in the driving or walking volume.
	var root := root_at(Vector3(-48, 0, 0))
	for z in [12.0, 48.0]:
		for x in [-9.0, 9.0]:
			cylinder(root, Vector3(x, 3.8, z), 0.12, 7.6, "625b45")
			box(root, Vector3(0.1, 0.12, 1.8), Vector3(x, 7.4, z), "524e3d")
		for offset in [-0.5, 0.5]:
			cable(root, Vector3(-9, 7.25, z + offset), Vector3(0, 6.55, z + offset))
			cable(root, Vector3(0, 6.55, z + offset), Vector3(9, 7.25, z + offset))
	for at in [Vector3(-57.5, 0, 28), Vector3(-38.3, 0, 3), Vector3(-38.5, 0, 55)]:
		var bin := root_at(at)
		cylinder(bin, Vector3(0, 0.55, 0), 0.4, 1.0, "485a4c")
		cylinder(bin, Vector3(0, 1.06, 0), 0.43, 0.09, "344b40")
		for i in 8:
			var angle := TAU * i / 8.0
			box(bin, Vector3(0.045, 0.8, 0.045), Vector3(cos(angle) * 0.4, 0.55, sin(angle) * 0.4), "72806a")
	var produce := root_at(Vector3(-38.4, 0, 52.3), -PI / 2)
	for i in 3:
		box(produce, Vector3(0.75, 0.8, 0.7), Vector3(-0.9 + i * 0.9, 0.4, 0), "8e7854")
		box(produce, Vector3(0.66, 0.1, 0.61), Vector3(-0.9 + i * 0.9, 0.86, 0), "576c49" if i % 2 == 0 else "8f6047")
		for j in 3:
			cylinder(produce, Vector3(-1.1 + i * 0.9 + j * 0.2, 0.98, 0.1), 0.1, 0.1, "8c8150")
	var board := root_at(Vector3(-38.6, 0, 57.8), -PI / 2)
	box(board, Vector3(0.75, 1.0, 0.15), Vector3(0, 0.65, 0), "364b42")
	text(board, Vector3(0, 0.7, 0.09), "DELI
COFFEE
$1.00", 0.15, "bfb99d")
	for x in [-0.35, 0.35]:
		box(board, Vector3(0.07, 1.1, 0.35), Vector3(x, 0.55, 0), "8d7b59")
	# A few chipped surface patches break the courtyard's large continuous slab.
	var yard := root_at(Vector3(-30, 0, 64))
	for offset in [Vector3(4, 0.085, -3), Vector3(-5, 0.085, 2), Vector3(1, 0.085, 4)]:
		box(yard, Vector3(2.2, 0.005, 1.1), offset, "59645b", "asphalt")


func period_details() -> void:
	var root := root_at(Vector3(-48, 0, 0))
	for z in [18.0, 54.0]:
		decal(root, Vector3(0.6, 0.099, z), Vector2(2.4, 9.0), "ps2/tire_scuffs", true)
	# Two period street mailboxes and old advertising at the pavement edges.
	for point in [Vector3(-57.8, 0, 24), Vector3(-38.2, 0, 45.5)]:
		var mail := root_at(point, PI / 2)
		for x in [-0.28, 0.28]:
			box(mail, Vector3(0.1, 0.5, 0.55), Vector3(x, 0.25, 0), "394c52", "metal")
		box(mail, Vector3(0.8, 1.0, 0.65), Vector3(0, 0.95, 0), "425a64", "metal", true)
		box(mail, Vector3(0.62, 0.09, 0.06), Vector3(0, 1.23, 0.36), "202d32")
		text(mail, Vector3(0, 0.95, 0.36), "U.S. MAIL", 0.11, "b0b3a5")
	var wall := root_at(Vector3(-60.92, 0, 4), PI / 2, building_near(Vector3(-72, 0, 14)))
	Materials.panel(wall, Vector3(0, 1.65, 0.3), Vector2(1.7, 1.8), "paper")
	for i in 2:
		var cone := root_at(Vector3(-56.7, 0, 35 + i * 1.0))
		box(cone, Vector3(0.5, 0.06, 0.5), Vector3(0, 0.03, 0), "565b4b")
		cylinder(cone, Vector3(0, 0.38, 0), 0.19, 0.7, "8d6a4b", 0.035)
		cylinder(cone, Vector3(0, 0.42, 0), 0.12, 0.12, "ada58c", 0.1)


func shop_clusters() -> void:
	# Uneven groups leave the clear walking strip next to each curb usable.
	for at in [Vector3(-59.2,0,11.8),Vector3(-38.0,0,2.0),Vector3(-59.0,0,61.3)]:
		var root := root_at(at)
		for i in 3:
			box(root,Vector3(0.7,0.5,0.6),Vector3(i*0.68,0.25,0),"98805c","cardboard")
		box(root,Vector3(1.5,0.07,0.7),Vector3(0.6,0.56,0),"7c7057","wood")
		papers(at,7,1.2)
		preload("res://scripts/contact_shadows.gd").stamp(root,Vector3(0.6,0.103,0),Vector2(2.7,1.4),0.24)
	# Record crates and a low display table beside the closed record shop.
	var records := root_at(Vector3(-59.1,0,24.8),PI/2)
	for i in 3:
		box(records,Vector3(0.55,0.48,0.5),Vector3(-0.65+i*0.65,0.24,0),"7c745d","wood")
		for j in 4:
			box(records,Vector3(0.04,0.4,0.42),Vector3(-0.85+i*0.65+j*0.11,0.63,0),"818a79" if j%2 else "765b51")
	# Outside seating at the pizza shop; kept away from the street and entrances.
	var pizza := root_at(Vector3(-58.5,0,67.8))
	cylinder(pizza,Vector3(0,0.85,0),0.55,0.07,"746c59")
	box(pizza,Vector3(0.09,0.8,0.09),Vector3(0,0.4,0),"434c43","metal")
	for x in [-0.9,0.9]:
		box(pizza,Vector3(0.45,0.06,0.5),Vector3(x,0.48,0),"6a6d58","wood")
		for z in [-0.2,0.2]:
			box(pizza,Vector3(0.05,0.5,0.05),Vector3(x,0.25,z),"485048","metal")
		box(pizza,Vector3(0.05,0.6,0.5),Vector3(x+signf(x)*0.22,0.76,0),"53604c","metal")
	trash_cluster(Vector3(-20.4,0,69.0))
