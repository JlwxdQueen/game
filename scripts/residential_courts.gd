extends "res://scripts/toolkit/build_host.gd"

const Materials = preload("res://scripts/city_materials.gd")
const Architecture = preload("res://scripts/street_architecture.gd")
const FLOOR := 2.8
const STONE := Color("a89e86")
const IRON := Color("34443e")
const RED := Color("914e39")
const TAN := Color("a89a77")
enum Layout { COURT, TERRACE, BRIDGE }
@export var layout: Layout
var builder := preload("res://scripts/district_builder.gd").new()
var street := preload("res://scripts/toolkit/local_street.gd").new()

func _ready() -> void:
	builder.world = self
	street.world = self
	street.random.seed = 2003
	match layout:
		Layout.COURT: courtyard()
		Layout.TERRACE: terrace()
		Layout.BRIDGE: passage()

# Rectangles in parcel coordinates. Each solid is an independent camera occluder
# and batching root, leaving courts and the space below the link open.
func wing(title: String, plan: Rect2, floors: int, tint: Color, base := 0.0) -> Node3D:
	var center := plan.get_center()
	var size := Vector3(plan.size.x, floors * FLOOR, plan.size.y)
	var body := block(title, size, Vector3(center.x, base + size.y/2, center.y), tint)
	body.add_to_group("camera_obstacle", true)
	body.add_to_group("street_decoration_root")
	Materials.apply(body, "brick_alt" if tint == TAN else "brick", tint)
	var origin := Node3D.new()
	body.add_child(origin)
	origin.position = -body.position
	var roof := base + size.y
	piece(origin, Vector3(center.x, roof + .015, center.y), Vector3(size.x-.02, .05, size.z-.02), "roof", Color("696961"))
	return origin

func piece(parent: Node3D, at: Vector3, size: Vector3, kind := "stone", tint := STONE) -> void:
	builder.detail(parent, "Trim", size, at, kind, tint)

# Only exposed wall runs receive cornices and windows. Local +Z points outdoors.
func wall(root: Node3D, start: Vector3, angle: float, length: float, floors: int, bays: int, door := -1, paired := false) -> Node3D:
	var face := Node3D.new()
	root.add_child(face)
	face.position = start
	face.rotation.y = angle
	var h := floors * FLOOR
	piece(face, Vector3(0, h-.24, .08), Vector3(length, .16, .24), "metal", IRON)
	piece(face, Vector3(0, h+.11, -.04), Vector3(length, .42, .32))
	piece(face, Vector3(0, h+.35, -.04), Vector3(length, .09, .48))
	if start.y == 0:
		piece(face, Vector3(0, .23, .025), Vector3(length, .46, .09))
	var pitch := length / bays
	for i in bays:
		var x := (i + .5) * pitch - length/2
		for level in floors:
			if level == 0 and i == door:
				entrance(face, x)
				continue
			var y := level * FLOOR + 1.48
			var width := 2.32 if paired else minf(1.48, pitch * .64)
			for offset in ([-.58, .58] if paired else [0.0]):
				var kind := "window_lit" if floors >= 4 and (i * 3 + level * 5 + bays) % 11 == 0 else "window"
				Materials.panel(face, Vector3(x + offset, y, .045), Vector2(1.13 if paired else width, 1.62), kind)
			piece(face, Vector3(x, y-.84, .09), Vector3(width+.22, .13, .24))
			piece(face, Vector3(x, y+.84, .055), Vector3(width+.16, .12, .16))
			if level > 0 and (i * 7 + level * 3 + bays) % 13 == 0:
				piece(face, Vector3(x, y-.54, .27), Vector3(.82, .43, .48), "metal", IRON)
				Materials.panel(face, Vector3(x, y-.54, .52), Vector2(.8, .41), "hvac")
	return face

func entrance(face: Node3D, x: float) -> void:
	Materials.panel(face, Vector3(x, 1.22, .12), Vector2(1.58, 2.4), "door")
	for side in [-.89, .89]:
		piece(face, Vector3(x+side, 1.19, .12), Vector3(.2, 2.38, .34))
	piece(face, Vector3(x, 2.45, .32), Vector3(2.24, .22, .85))
	piece(face, Vector3(x, 2.59, .32), Vector3(2.36, .08, .92), "metal", IRON)
	piece(face, Vector3(x, .08, .35), Vector3(2.1, .16, .78))

func escape(face: Node3D, x: float, floors: int) -> void:
	var stairs := Architecture.FireEscape.instantiate()
	stairs.floors = floors
	stairs.position = Vector3(x, 0, .08)
	face.add_child(stairs)

func service(root: Node3D, at: Vector3) -> void:
	piece(root, at + Vector3.UP*.88, Vector3(3.1, 1.76, 2.5), "brick", TAN)
	piece(root, at + Vector3.UP*1.78, Vector3(3.36, .14, 2.76), "roof", Color("696961"))
	Materials.panel(root, at + Vector3(0, .84, 1.27), Vector2(1.04, 1.62), "door")

func equipment(root: Node3D, at: Vector3, scene: PackedScene = Architecture.HVAC) -> void:
	var unit := scene.instantiate() as Node3D
	unit.position = at + Vector3.UP*.04
	root.add_child(unit)

func courtyard() -> void:
	var rear := wing("Rear", Rect2(-11, -10, 22, 7), 5, RED)
	wall(rear, Vector3(0, 0, -10), PI, 22, 5, 8)
	wall(rear, Vector3(0, 0, -3), 0, 8, 5, 3, 1)
	wall(rear, Vector3(-7.5, 4*FLOOR, -3), 0, 7, 1, 2)
	wall(rear, Vector3(7.5, 3*FLOOR, -3), 0, 7, 2, 2)
	for side in [-1, 1]:
		wall(rear, Vector3(11*side, 0, -6.5), side*PI/2, 7, 5, 2)
	builder.water_tank(rear, Vector3(-6, 14.04, -6))
	service(rear, Vector3(4, 14.04, -7))
	for side in [-1, 1]:
		var floors := 4 if side < 0 else 3
		var depth := 12
		var x: float = side * 7.5
		var arm := wing("Walkup", Rect2(x-3.5, -3, 7, depth), floors, RED)
		var front := wall(arm, Vector3(x, 0, depth-3), 0, 7, floors, 2, 0 if side < 0 else 1)
		wall(arm, Vector3(side*11, 0, depth*.5-3), side*PI/2, depth, floors, 4)
		var court := wall(arm, Vector3(side*4, 0, depth*.5-3), -side*PI/2, depth, floors, 3, -1, true)
		if side < 0:
			escape(court, 0, floors)
			service(arm, Vector3(x, floors*FLOOR+.04, -.8))
			equipment(arm, Vector3(x-1.6, floors*FLOOR, 3.5))
		else:
			escape(front, -1.7, floors)
			equipment(arm, Vector3(x, floors*FLOOR, 2))
			piece(arm, Vector3(x+1.6, floors*FLOOR+.23, 3.6), Vector3(.47, .38, 6.8), "metal", IRON)
			piece(arm, Vector3(x+.8, floors*FLOOR+.23, 2), Vector3(1.18, .38, .45), "metal", IRON)
		equipment(arm, Vector3(x+1.6, floors*FLOOR, depth-5), Architecture.Vent)
	# Low masonry fence with a clear 4.8 m opening between the piers.
	for side in [-1, 1]:
		var fence := block("CourtFence", Vector3(1.6, .94, .36), Vector3(3.2*side, .47, 8.6), RED)
		Materials.apply(fence, "brick", RED)
		fence.add_to_group("street_decoration_root")
		piece(fence, Vector3(0, .5, 0), Vector3(1.66, .1, .44))
		for i in 8:
			piece(fence, Vector3(i*.2-.7, .76, 0), Vector3(.045, .5, .045), "metal", IRON)
		piece(fence, Vector3(0, 1.02, 0), Vector3(1.6, .06, .06), "metal", IRON)
	street.papers(Vector3(-2.7, -.076, 5.2), 5, .62)
	street.bench(Vector3(3.25, 0, 3), -PI/2)
	street.bench(Vector3(-3.25, 0, 6.6), PI/2)

func terrace() -> void:
	var podium := wing("Barbershop", Rect2(-10, -9, 20, 17), 1, TAN)
	street.target = podium
	var shop := street.shopfront(Vector3(-5, 0, 8.05), 0, "BARBER  SHOP", Color("783e36"), false)
	shop.scale.y = .96
	for i in 4:
		piece(podium, Vector3(-8.9+i*2.6, 3.0, 7.92), Vector3(.1, .52, .1), "metal", IRON)
	piece(podium, Vector3(-5, 3.32, 7.92), Vector3(9.8, .12, .24), "metal", IRON)
	wall(podium, Vector3(5, 0, 8), 0, 10, 1, 3, 1)
	wall(podium, Vector3(0, 0, -9), PI, 20, 1, 6, 1)
	for side in [-1, 1]:
		wall(podium, Vector3(side*10, 0, -.5), side*PI/2, 17, 1, 5)
	var mid := wing("Maisonettes", Rect2(-9, -8, 17, 12), 2, TAN, FLOOR)
	wall(mid, Vector3(-.5, FLOOR, 4), 0, 17, 2, 4, -1, true)
	wall(mid, Vector3(-.5, FLOOR, -8), PI, 17, 2, 6)
	wall(mid, Vector3(-9, FLOOR, -2), -PI/2, 12, 2, 4)
	wall(mid, Vector3(8, FLOOR, -2), PI/2, 12, 2, 3, -1, true)
	var top := wing("Penthouse", Rect2(-7, -7, 10, 7), 2, RED, 3*FLOOR)
	wall(top, Vector3(-2, 3*FLOOR, 0), 0, 10, 2, 3, 2)
	wall(top, Vector3(-2, 3*FLOOR, -7), PI, 10, 2, 3)
	wall(top, Vector3(-7, 3*FLOOR, -3.5), -PI/2, 7, 2, 2)
	wall(top, Vector3(3, 3*FLOOR, -3.5), PI/2, 7, 2, 2)
	service(top, Vector3(-4, 14.04, -4))
	equipment(mid, Vector3(5.5, 8.4, -3))
	equipment(podium, Vector3(7, 2.8, 6))
	for x in [-8, -5, -2, 1, 4, 7]:
		piece(mid, Vector3(x, 8.98, 3.8), Vector3(.09, 1.1, .09), "metal", IRON)
	for y in [9.05, 9.52]:
		piece(mid, Vector3(-.5, y, 3.8), Vector3(15, .075, .075), "metal", IRON)

func passage() -> void:
	for side in [-1, 1]:
		var x: float = side * 7.5
		var z: float = side * 1.5
		var floors := 5 if side > 0 else 4
		var slab := wing("Flats", Rect2(x-4, z-8, 8, 16), floors, TAN if side > 0 else RED)
		var front := wall(slab, Vector3(x, 0, z+8), 0, 8, floors, 3, 1)
		wall(slab, Vector3(x, 0, z-8), PI, 8, floors, 2, -1, true)
		wall(slab, Vector3(side*11.5, 0, z), side*PI/2, 16, floors, 5)
		for end in [-1, 1]:
			var length: float = 6 + end*z
			wall(slab, Vector3(side*3.5, 0, end*(2+length/2)), -side*PI/2, length, floors, 2)
		wall(slab, Vector3(side*3.5, 0, 0), -side*PI/2, 4, 2, 1, 0)
		if side > 0:
			wall(slab, Vector3(3.5, 4*FLOOR, 0), -PI/2, 4, 1, 1)
			service(slab, Vector3(x, 14.04, 4))
		else:
			escape(front, 0, floors)
			equipment(slab, Vector3(x, 11.2, 3))
		for dz in [-4, -2]:
			equipment(slab, Vector3(x+1.8, floors*FLOOR, z+dz), Architecture.Vent)
	street.trash_cluster(Vector3(1.95, 0, 3.3))
	var link := wing("Gallery", Rect2(-3.5, -2, 7, 4), 2, TAN, 2*FLOOR)
	for side in [-1, 1]:
		wall(link, Vector3(0, 2*FLOOR, side*2), 0 if side > 0 else PI, 7, 2, 2, -1, true)
		piece(link, Vector3(0, 5.72, side*2), Vector3(7, .24, .28), "metal", IRON)
