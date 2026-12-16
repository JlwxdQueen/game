extends RefCounted

const Materials = preload("res://scripts/city_materials.gd")
const Layout = preload("res://scripts/district_layout.gd")
var world: Node3D


func build(parent: Node3D) -> void:
	world = parent
	world.block("Ground", Vector3(290, 0.6, 250), Vector3(0, -0.3, 0), Color("777c79"))
	flat_rect("Water", Layout.WATER, Color("355866"), 0.01)
	for id: String in Layout.DISTRICT_RECTS:
		var color := Color("86837a") if id == "home" else (Color("777e7b") if id == "yards" else Color("7e8987"))
		flat_rect("DistrictPavement", Layout.DISTRICT_RECTS[id], color, 0.02)
	for road: Rect2 in Layout.ROADS:
		flat_rect("Road", road, Color("424b54"), 0.05)
		road_marks(road)
	for x in [-96.0, -48.0, 0.0, 64.0, 100.0]:
		for z in [-66.0, -16.0, 40.0, 78.0]:
			crossing(Vector3(x, 0, z))
	# Visible edges: quay rail, back walls and end-of-street gates.
	for x in [-118.0, 118.0]:
		world.block("Boundary", Vector3(1, 2, 194), Vector3(x, 1, 0), Color("5d6b6d"))
	for z in [-96.0, 96.0]:
		world.block("Boundary", Vector3(237, 1.4, 1), Vector3(0, 0.7, z), Color("5d6b6d"))
	for x in range(-112, 113, 12):
		world.block("QuayPost", Vector3(0.6, 2.2, 0.6), Vector3(x, 1.1, -95.8), Color("c4c6b7"), false)
	build_residential()
	build_warehouses()
	build_port()
	street_props()
	street_finish()
	preload("res://scripts/reference_street.gd").new().build(world)
	preload("res://scripts/street_architecture.gd").new().build(world, self)
	preload("res://scripts/street_surfaces.gd").new().build(world)
	preload("res://scripts/city_mesh_batch.gd").finish(world)
	place_label("ЖИЛОЙ КВАРТАЛ", Vector3(-76, 2.5, 40), Color("dfc99e"))
	place_label("СКЛАДСКОЙ ПРОЕЗД", Vector3(32, 2.5, 40), Color("d0d5b3"))
	place_label("ПОРТОВАЯ УЛИЦА", Vector3(14, 2.5, -66), Color("add5df"))


func flat_rect(title: String, rect: Rect2, color: Color, height: float) -> void:
	var node: Node3D = world.block(title, Vector3(rect.size.x, 0.02, rect.size.y), Vector3(rect.get_center().x, height, rect.get_center().y), color, false)
	var kind := "asphalt" if title in ["Road", "HomeCourtyard"] else ("water" if title == "Water" else "concrete")
	Materials.apply(node, kind, Color("a0a5a6") if title == "Road" else (Color("a9aaa0") if title == "HomeCourtyard" else color.lightened(0.15)))


func road_marks(road: Rect2) -> void:
	var vertical := road.size.y > road.size.x
	var length := road.size.y if vertical else road.size.x
	for i in range(0, int(length), 8):
		var point := road.position + Vector2(road.size.x * 0.5, i + 2.0) if vertical else road.position + Vector2(i + 2.0, road.size.y * 0.5)
		var intersection := false
		for other: Rect2 in Layout.ROADS:
			if other != road and other.grow(1.0).has_point(point):
				intersection = true
		if not intersection:
			world.block("LaneDash", Vector3(0.15, 0.02, 2.5) if vertical else Vector3(2.5, 0.02, 0.15), Vector3(point.x, 0.075, point.y), Color("d7c58c"), false)


func crossing(at: Vector3) -> void:
	for side in [-1, 1]:
		for stripe in range(-3, 4):
			world.block("Crosswalk", Vector3(0.85, 0.02, 2.6), at + Vector3(stripe * 1.6, 0.08, side * 9.0), Color("cdd2c8"), false)
			world.block("Crosswalk", Vector3(2.6, 0.02, 0.85), at + Vector3(side * 9.0, 0.08, stripe * 1.6), Color("cdd2c8"), false)


func building(title: String, at: Vector2, size: Vector3, color: Color, profile: Resource = null) -> Node3D:
	var node: Node3D = world.block(title, size, Vector3(at.x, size.y * 0.5, at.y), color)
	node.add_to_group("camera_obstacle")
	node.add_to_group("map_building")
	node.set_meta("map_rect", Rect2(at - Vector2(size.x, size.z) * 0.5, Vector2(size.x, size.z)))
	node.set_meta("map_color", color.darkened(0.2))
	if profile != null:
		node.set_meta("building_profile", profile)
		node.set_meta("building_variant", profile.id)
	var container := title == "Container"
	Materials.apply(node, "metal" if container else (profile.brick_kind if profile != null else "brick"), color.lightened(0.26))
	if container:
		detail(node, "ContainerRoof", Vector3(size.x, 0.08, size.z), Vector3(0, size.y * 0.5 + 0.06, 0), "metal", color)
		return node
	facade(node, size, title.begins_with("Home") or title == "CourtyardApartment")
	return node


# Decoration has no collision: the tested building footprints and all streets stay intact.
func detail(parent: Node3D, title: String, size: Vector3, offset: Vector3, kind: String, color: Color) -> Node3D:
	var node: Node3D = world.block(title, size, Vector3.ZERO, color, false)
	Materials.apply(node, "stone" if kind == "concrete" else kind, color)
	node.reparent(parent, false)
	node.position = offset
	return node


func facade(node: Node3D, size: Vector3, residential: bool) -> void:
	var h := size.y * 0.5
	var profile: Resource = node.get_meta("building_profile") if node.has_meta("building_profile") else null
	var window_width: float = profile.window_width if profile != null else 1.5
	var spacing: float = profile.window_spacing if profile != null else 3.8
	var stone := Color("9c998b")
	var dark := Color("262e30")
	# Recessed tar roof, cornice and parapets catch the sky light.
	detail(node, "TarRoof", Vector3(size.x, 0.12, size.z), Vector3(0, h + 0.07, 0), "roof", Color("8a9395"))
	for z in [-1.0, 1.0]:
		detail(node, "Parapet", Vector3(size.x + 0.4, 0.48, 0.3), Vector3(0, h + 0.3, z * size.z * 0.5), "concrete", stone)
		detail(node, "Cornice", Vector3(size.x + 0.65, 0.22, 0.5), Vector3(0, h - 0.32, z * size.z * 0.5), "concrete", stone)
	for x in [-1.0, 1.0]:
		detail(node, "Parapet", Vector3(0.3, 0.48, size.z), Vector3(x * size.x * 0.5, h + 0.3, 0), "concrete", stone)
		detail(node, "Cornice", Vector3(0.5, 0.22, size.z), Vector3(x * size.x * 0.5, h - 0.32, 0), "concrete", stone)
	for axis in [0, 1]:
		var width := size.x if axis == 0 else size.z
		var depth := size.z if axis == 0 else size.x
		var count := maxi(1, int(width / spacing))
		for side in [-1.0, 1.0]:
			for floor_index in range(maxi(1, int(size.y / 2.7))):
				var y := -h + 1.7 + floor_index * 2.7
				for i in count:
					var u := -width * 0.5 + (i + 0.5) * width / count
					var at := Vector3(u, y, side * (depth * 0.5 + 0.08)) if axis == 0 else Vector3(side * (depth * 0.5 + 0.08), y, u)
					var lit := (i + floor_index * 3 + int(abs(node.position.x))) % 9 == 0
					var facing := (0.0 if side > 0 else PI) if axis == 0 else (PI / 2 if side > 0 else -PI / 2)
					Materials.panel(node, at, Vector2(window_width, 1.65), "window_lit" if lit else "window", facing)
					var reveal := Node3D.new()
					node.add_child(reveal)
					reveal.position = at
					reveal.rotation.y = facing
					for x in [-window_width * 0.5 - 0.025, window_width * 0.5 + 0.025]:
						detail(reveal, "WindowReveal", Vector3(0.065, 1.72, 0.1), Vector3(x, 0, 0.025), "stone", stone)
					detail(reveal, "WindowHeader", Vector3(window_width + 0.14, 0.07, 0.12), Vector3(0, 0.84, 0.03), "stone", stone)

					var sill := Vector3(window_width + 0.18, 0.09, 0.24) if axis == 0 else Vector3(0.24, 0.09, window_width + 0.18)
					detail(node, "WindowSill", sill, at + Vector3(0, -0.85, 0), "concrete", stone)
	# Ground-floor stonework and horizontal bands distinguish apartments from sheds.
	if residential:
		for z in [-1.0, 1.0]:
			detail(node, "StoneBase", Vector3(size.x + 0.1, 0.5, 0.22), Vector3(0, -h + 0.25, z * size.z * 0.5), "concrete", Color("777c76"))
			detail(node, "FloorBand", Vector3(size.x + 0.18, 0.13, 0.28), Vector3(0, -h + 2.7, z * size.z * 0.5), "concrete", stone)
		# Downpipe and chunky window air conditioners, readable at a distance.
		for x in [-size.x * 0.5 + 0.35, size.x * 0.5 - 0.35]:
			detail(node, "Downpipe", Vector3(0.13, size.y, 0.15), Vector3(x, 0, size.z * 0.5 + 0.2), "metal", Color("555e5b"))
		for i in 2:
			detail(node, "AirConditioner", Vector3(1.0, 0.5, 0.65), Vector3(-size.x * 0.3 + i * size.x * 0.55, -h + 3.75, size.z * 0.5 + 0.35), "metal", Color("aaa899"))
	# The service clusters are added as reusable modules by street_architecture.
	if not residential:
		var unit: Node3D = preload("res://scenes/props/roof_hvac.tscn").instantiate()
		node.add_child(unit)
		unit.position = Vector3(-size.x * 0.2, h + 0.15, -size.z * 0.1)
		unit.scale = Vector3(1.7, 1.5, 1.7)
	if profile == null:
		detail(node, "Chimney", Vector3(1.2, 1.6, 1.6), Vector3(size.x * 0.3, h + 0.8, size.z * 0.25), "brick", Color("947a66"))
	if residential and size.x > 15 and (profile == null or profile.roof_layout in [0, 3, 4]):
		water_tank(node, Vector3(-size.x * 0.22, h, size.z * 0.2))
		# Street-facing escape modules are placed by street_architecture.
	elif not residential:
		detail(node, "LoadingShutter", Vector3(4.5, 3.3, 0.15), Vector3(0, -h + 1.65, size.z * 0.5 + 0.1), "metal", Color("64706d"))
		Materials.panel(node, Vector3(0, -h + 1.65, size.z * 0.5 + 0.19), Vector2(4.5, 3.3), "shutter")


func water_tank(parent: Node3D, at: Vector3) -> void:
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			detail(parent, "TankLeg", Vector3(0.18, 1.8, 0.18), at + Vector3(x, 0.9, z), "plain", Color("343b3c"))
	for cap in [false, true]:
		var mesh := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.0 if cap else 1.5
		cylinder.bottom_radius = 1.7 if cap else 1.5
		cylinder.height = 0.8 if cap else 2.6
		cylinder.radial_segments = 12
		mesh.mesh = cylinder
		mesh.position = at + Vector3(0, 4.5 if cap else 2.9, 0)
		mesh.material_override = Materials.get_material("metal", Color("716d59"))
		parent.add_child(mesh)
	for y in [2.0, 3.7]:
		detail(parent, "TankBand", Vector3(3.05, 0.12, 0.15), at + Vector3(0, y, 1.45), "plain", Color("323b3b"))




func build_residential() -> void:
	preload("res://scripts/demo_block.gd").new().build(self)
	flat_rect("HomeCourtyard", Rect2(-40, 57, 22, 13), Color("9b9788"), 0.06)
	world.block("ShopAwning", Vector3(8, 0.2, 1.7), Vector3(-32, 3.2, 56.8), Color("4d856f"), false)
	world.block("ShopDoor", Vector3(1.4, 2.5, 0.06), Vector3(-32, 1.25, 56.04), Color("36514a"), false)
	place_label("ДОМ / ТОЧКА", Vector3(-32, 4.7, 54), Color("c4dfae"))
	place_label("ТИР", Layout.TARGET + Vector3(0, 3.5, 0), Color("e4cc8f"))
	world.block("Cover", Vector3(3, 2, 1.2), Vector3(-36, 1, 69), Color("637680"))


func build_warehouses() -> void:
	building("Warehouse", Vector2(22, 9), Vector3(20, 6, 26), Color("85836d"))
	building("Warehouse", Vector2(84, 10), Vector3(18, 7, 28), Color("797369"))
	building("Warehouse", Vector2(30, 60), Vector3(38, 5, 20), Color("8c8069"))
	building("Warehouse", Vector2(82, 60), Vector3(14, 6, 20), Color("827869"))
	flat_rect("LoadingYard", Rect2(35, -3, 18, 31), Color("989c89"), 0.06)
	for at in [Vector3(40, 0, 3), Vector3(51, 0, 25), Vector3(12, 0, 61)]:
		world.block("CrateCover", Vector3(3, 1.7, 2), at + Vector3.UP * 0.85, Color("b29863"))
	for x in [17.0, 27.0]:
		world.block("LoadingDoor", Vector3(5, 3, 0.06), Vector3(x, 1.5, 22.04), Color("4c5a59"), false)
	place_label("ПОГРУЗОЧНЫЙ ДВОР", Vector3(43, 3, 27), Color("d8d5a5"))


func build_port() -> void:
	building("PortWarehouse", Vector2(-24, -44), Vector3(30, 8, 24), Color("777f7b"))
	building("PortWarehouse", Vector2(-74, -42), Vector3(24, 6, 24), Color("78847b"))
	building("PortWarehouse", Vector2(32, -44), Vector3(40, 6, 20), Color("72807d"))
	flat_rect("Quay", Rect2(-110, -94, 220, 18), Color("9baba7"), 0.06)
	for x in [-48.0, -28.0, 12.0, 28.0, 86.0, 102.0]:
		var color := Color("8a5c4c") if int(x) % 3 == 0 else Color("537d80")
		building("Container", Vector2(x, -83), Vector3(10, 3, 5), color)
		if x in [-28.0, 86.0]:
			var stack: Node3D = world.block("ContainerStack", Vector3(10, 2.8, 5), Vector3(x, 4.4, -83), color.darkened(0.15))
			stack.add_to_group("camera_obstacle")
	for x in [-84.0, 12.0]:
		world.block("CranePillar", Vector3(2.5, 13, 2.5), Vector3(x, 6.5, -90), Color("b7a05f"))
		world.block("CraneArm", Vector3(20, 1.2, 1.2), Vector3(x + 6, 12.4, -90), Color("b7a05f"), false)
		world.block("CraneCable", Vector3(0.12, 7, 0.12), Vector3(x + 14, 8.3, -90), Color("364750"), false)
	world.block("SupplierBooth", Vector3(5, 3, 5), Vector3(76, 1.5, -66), Color("608780"))
	place_label("ПОРТОВЫЕ ВОРОТА", Vector3(64, 3.8, -59), Color("acd7df"))


func street_props() -> void:
	# Keep driving lanes clear; decoration sits on the pavement, not the road grid.
	for at in [Vector2(-58, 31), Vector2(-38, 31), Vector2(10, 31), Vector2(54, 31), Vector2(-58, -26), Vector2(54, -26)]:
		world.block("LampPost", Vector3(0.22, 5, 0.22), Vector3(at.x, 2.5, at.y), Color("40515a"), false)
		var head: Node3D = world.block("LampHead", Vector3(1.2, 0.25, 0.5), Vector3(at.x + 0.4, 5, at.y), Color("d3cba5"), false)
		Materials.apply(head, "lamp", Color("b8a47a"))
		var light := OmniLight3D.new()
		light.position = Vector3(at.x + 0.4, 4.7, at.y)
		light.light_color = Color("ffd0a0")
		light.light_energy = 1.7
		light.omni_range = 10.0
		world.add_child(light)
	for at in [Vector3(-58, 0, 64), Vector3(10, 0, -2), Vector3(90, 0, -30)]:
		world.block("Bin", Vector3(1.1, 1.2, 1.1), at + Vector3.UP * 0.6, Color("526b62"))


func place_label(text: String, at: Vector3, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.font_size = 34
	label.pixel_size = 0.01
	label.modulate = color
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	world.add_child(label)


func street_finish() -> void:
	# Individual curb sections stop at crossroads; all are purely decorative.
	for road: Rect2 in Layout.ROADS:
		var vertical := road.size.y > road.size.x
		var length := road.size.y if vertical else road.size.x
		for side in [-1.0, 1.0]:
			for i in range(2, int(length) - 2, 2):
				var center := road.position + (Vector2(road.size.x * 0.5 + side * 7.3, i) if vertical else Vector2(i, road.size.y * 0.5 + side * 7.3))
				var blocked := false
				for other: Rect2 in Layout.ROADS:
					if other != road and other.grow(0.9).has_point(center):
						blocked = true
				if not blocked:
					var curb: Node3D = world.block("Curb", Vector3(0.35, 0.16, 1.94) if vertical else Vector3(1.94, 0.16, 0.35), Vector3(center.x, 0.13, center.y), Color("a6a69a"), false)
					Materials.apply(curb, "stone", Color("b9b9ac"))
	# Drainage grates, road repairs and oil stains give large surfaces a human scale.
	for at in [Vector3(-54, 0.081, 56), Vector3(-42, 0.081, 18), Vector3(58, 0.081, -44), Vector3(6, 0.081, 61), Vector3(94, 0.081, 20)]:
		world.block("DrainFrame", Vector3(0.8, 0.025, 1.3), at, Color("4d5656"), false)
		for i in 6:
			world.block("DrainSlit", Vector3(0.6, 0.025, 0.08), at + Vector3(0, 0.02, -0.5 + i * 0.2), Color("222b2e"), false)
	# Flat, irregular glossy patches, rather than a uniformly mirrored road.
	for at in [Vector3(-50, 0.069, 49), Vector3(-45, 0.069, 28), Vector3(62, 0.069, -47), Vector3(23, 0.069, 39), Vector3(-97, 0.069, -20)]:
		var mesh := MeshInstance3D.new()
		var puddle := ImmediateMesh.new()
		puddle.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 13:
			var a := TAU * i / 13.0
			var b := TAU * (i + 1) / 13.0
			puddle.surface_set_normal(Vector3.UP)
			puddle.surface_add_vertex(Vector3.ZERO)
			puddle.surface_add_vertex(Vector3(cos(b), 0, sin(b)) * (0.85 + 0.15 * sin(b * 3)))
			puddle.surface_add_vertex(Vector3(cos(a), 0, sin(a)) * (0.85 + 0.15 * sin(a * 3)))
		puddle.surface_end()
		mesh.mesh = puddle
		mesh.position = at
		mesh.scale = Vector3(1.1, 1, 3.6)
		mesh.material_override = Materials.get_material("water", Color("3e4d53"))
		world.add_child(mesh)
	shop_sign(Vector3(-32, 3.0, 56.15), "DELI  •  GROCERY", Color("d0c49c"), Color("304e48"))
	shop_sign(Vector3(22, 4.7, 22.16), "EASTSIDE  STORAGE", Color("b9bda7"), Color("344541"))
	shop_sign(Vector3(-74, 4.7, -29.8), "HARBOR  FREIGHT", Color("bfab80"), Color("39474a"))
	var light := OmniLight3D.new()
	light.position = Vector3(-32, 3.0, 58)
	light.light_color = Color("ffd19a")
	light.light_energy = 2.0
	light.omni_range = 9.0
	world.add_child(light)
	# Striped fabric awning and a few large readable storefront details.
	for x in [-35.0, -29.0]:
		var pane: Node3D = world.block("Shopfront", Vector3(2.8, 2, 0.1), Vector3(x, 1.4, 56.1), Color("344e4c"), false)
		Materials.panel(pane, Vector3(0, 0, 0.06), Vector2(2.8, 2), "shopfront")


func shop_sign(at: Vector3, text: String, ink: Color, board: Color) -> void:
	var sign: Node3D = world.block("SignBoard", Vector3(8.5, 0.85, 0.14), at, board, false)
	Materials.apply(sign, "metal", board)
	var label := Label3D.new()
	label.text = text
	label.position = at + Vector3(0, 0, 0.09)
	label.font_size = 48
	label.pixel_size = 0.008
	label.modulate = ink
	label.outline_size = 0
	world.add_child(label)
