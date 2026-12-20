extends RefCounted

const Materials = preload("res://scripts/city_materials.gd")
var parent: Node3D
var paint: Color


enum { SEDAN, HATCHBACK, WAGON, VAN }
const TRIM = Color("29312f")
const GLASS = Color("334449")
const STEEL = Color("777c73")
const IVORY = Color("cec6a6")


enum Tile { WINDSHIELD, WINDOW, HOOD, ROOF, DOOR, CHECKER, RIBS, FREIGHT }
const ATLAS = preload("res://assets/textures/fleet_panels.png")
static var panel_material: StandardMaterial3D
var panels := SurfaceTool.new()


func _init(host: Node3D, tint: Color) -> void:
	parent = host
	paint = tint


func build(model: int, width: float, length: float) -> void:
	panels.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := width * 0.5
	var end := length * 0.5
	var belt := 1.07 if model == VAN else 0.91
	var front := -end + 0.06
	var rear := end - 0.06
	_body(w, front, rear, belt)
	match model:
		SEDAN:
			_cabin(0.82, belt, -1.21, 1.31, 0.65, 1.43, -0.51, 0.74, [0.12])
			_top(Tile.ROOF, 0.72, belt+0.009, 1.32, rear-0.14)
			# Narrow rear deck lip and a chrome strip across the trunk.
			box(Vector3(1.43,0.055,0.08), Vector3(0,belt,rear-0.10), "car_paint", paint)
			box(Vector3(1.25,0.045,0.04), Vector3(0,0.72,rear), "metal", STEEL)
		HATCHBACK:
			_cabin(0.82, belt, -1.13, 1.60, 0.68, 1.44, -0.52, 1.12, [0.42])
			box(Vector3(1.39,0.065,0.18), Vector3(0,1.49,1.11), "car_paint", paint)
			_top(Tile.WINDOW, 0.46, 1.50, -0.31, 0.34)
			box(Vector3(0.65,0.045,0.05), Vector3(0,1.46,1.19), "plain", Color("963e32"))
		WAGON:
			_cabin(0.82, belt, -1.22, 2.08, 0.71, 1.47, -0.58, 1.86, [0.09,1.03])
			for side in [-1,1]:
				box(Vector3(0.065,0.085,2.25), Vector3(side*0.61,1.56,0.67), "rubber", TRIM)
			for z in [-0.23,1.44]:
				box(Vector3(1.34,0.055,0.075), Vector3(0,1.59,z), "metal", STEEL)
		VAN:
			_panel_van(belt, rear)
	var hood_end := [-1.21,-1.13,-1.22,-1.72]
	_hood(w, belt, front, hood_end[model])
	var axle := [1.29,1.12,1.36,1.42]
	for side in [-1,1]:
		var x: float = side*(w+0.005)
		if model == HATCHBACK:
			_side(Tile.DOOR, x, 0.48, 0.84, -0.92, 0.47)
		elif model == VAN:
			_side(Tile.DOOR, x, 0.48, 1.0, -1.33, -0.34)
			_side(Tile.ROOF, x, 0.48, 1.0, -0.33, 1.92)
		else:
			_side(Tile.DOOR, x, 0.48, 0.84, -1.04, 0.10)
			_side(Tile.DOOR, x, 0.48, 0.84, 0.11, 1.07)
		for z in [-axle[model], axle[model]]:
			_wheel(Vector3(side*(w-0.045),0.33,z))
		# Retain the original clearance envelope, including mirror tips.
		var mirror_z := -1.23 if model == VAN else -0.79
		box(Vector3(0.16,0.065,0.09), Vector3(side*(w-0.04),belt+0.09,mirror_z), "rubber", TRIM)
		box(Vector3(0.19,0.12,0.17), Vector3(side*(w+0.1),belt+0.12,mirror_z), "car_paint", paint)
		box(Vector3(width-0.13,0.15,0.13), Vector3(0,0.40,side*end), "rubber", TRIM)
		box(Vector3(0.40,0.16,0.04), Vector3(0,0.56,side*(end-0.05)), "plain", IVORY)
		box(Vector3(0.38,0.15,0.10), Vector3(side*0.56,belt-0.17,front), "plain", IVORY)
		var tall := model == VAN or model == WAGON
		var lamp := Vector3(0.17,0.42,0.10) if tall else Vector3(0.34,0.18,0.10)
		box(lamp, Vector3(side*(w-0.21),belt-0.16,rear), "plain", Color("963e32"))
	box(Vector3(0.65,0.15,0.07), Vector3(0,belt-0.17,front), "rubber", TRIM)
	_finish_panels()


func _panel_van(belt: float, rear: float) -> void:
	_cabin(0.86, belt, -1.72, -0.28, 0.78, 1.94, -1.26, -0.30, [])
	box(Vector3(1.79,0.98,2.60), Vector3(0,1.55,0.94), "car_paint", paint)
	box(Vector3(1.68,0.11,3.43), Vector3(0,2.00,0.48), "car_paint", paint)
	_top(Tile.RIBS, 0.77, 2.065, -1.19, 2.15)
	for side in [-1,1]:
		_side(Tile.ROOF, side*0.90, 1.09, 2.0, -0.34, 2.22)
		box(Vector3(0.035,0.05,2.43), Vector3(side*0.91,1.23,0.98), "rubber", TRIM)
		box(Vector3(0.065,0.06,2.34), Vector3(side*0.51,2.095,0.47), "metal", STEEL)
		var x: float = side*0.41
		_panel(Tile.WINDOW, Vector3(x+0.36,1.28,rear-0.04),Vector3(x-0.36,1.28,rear-0.04),
			Vector3(x-0.36,1.89,rear-0.04),Vector3(x+0.36,1.89,rear-0.04))
	box(Vector3(0.038,1.19,0.035), Vector3(0,1.42,rear-0.04), "rubber", TRIM)
	for z in [-0.53,1.45]:
		box(Vector3(1.76,0.055,0.09), Vector3(0,2.12,z), "rubber", TRIM)


func _body(w: float, nose: float, tail: float, deck: float) -> void:
	var lower := _ring(w - 0.06, 0.32, nose, tail)
	var waist := _ring(w, deck - 0.14, nose, tail)
	var upper := _ring(w - 0.06, deck, nose + 0.06, tail - 0.06)
	_join(lower, waist)
	_join(waist, upper)
	_cap(upper)


func _hood(w: float, belt: float, nose: float, back: float) -> void:
	var hood_width := w-0.18
	var y := belt+0.009
	_panel(Tile.HOOD, Vector3(hood_width,y,back),Vector3(-hood_width,y,back),
		Vector3(-hood_width,y,nose+0.14),Vector3(hood_width,y,nose+0.14))


# Clockwise from front left, with clipped corners for the hood and glass.
func _ring(w: float, y: float, front: float, rear: float) -> Array:
	var c := 0.13
	return [
		Vector3(-w+c,y,front), Vector3(w-c,y,front),
		Vector3(w,y,front+c), Vector3(w,y,rear-c),
		Vector3(w-c,y,rear), Vector3(-w+c,y,rear),
		Vector3(-w,y,rear-c), Vector3(-w,y,front+c)
	]


func _join(bottom: Array, top: Array, windows := false) -> void:
	for i in 8:
		var j := (i+1)%8
		if windows and i in [2,6]:
			continue # Side panes are split at the door posts.
		var glass := windows and i%2 == 0
		if glass:
			_panel(Tile.WINDSHIELD if i == 0 else Tile.WINDOW, bottom[i],bottom[j],top[j],top[i])
		else:
			quad([bottom[i],bottom[j],top[j],top[i]], "car_paint", paint)


func _cap(ring: Array) -> void:
	for indices in [[0,1,2,7],[7,2,3,6],[6,3,4,5]]:
		quad([ring[indices[0]],ring[indices[1]],ring[indices[2]],ring[indices[3]]], "car_paint", paint)


func _cabin(w: float, y: float, front: float, rear: float, r: float, h: float, start: float, finish: float, posts: Array) -> void:
	var rim := _ring(r,h,start,finish)
	var base := _ring(w,y,front,rear)
	_join(base,rim,true)
	for side in [-1,1]:
		var cuts := [front+0.13] + posts + [rear-0.13]
		var tops := [start+0.13] + posts + [finish-0.13]
		for i in range(cuts.size()-1):
			var a := Vector3(side*w,y,cuts[i])
			var b := Vector3(side*w,y,cuts[i+1])
			var c := Vector3(side*r,h,tops[i+1])
			var d := Vector3(side*r,h,tops[i])
			if side > 0:
				_panel(Tile.WINDOW,a,b,c,d)
			else:
				_panel(Tile.WINDOW,b,a,d,c)
	var roof := _ring(r-0.055,h+0.04,start+0.04,finish-0.04)
	_join(rim,roof)
	_cap(roof)
	_top(Tile.ROOF, r-0.1, h+0.048, start+0.09, finish-0.09)


# Straight sidewalls need no intermediate rings.
func _wheel(at: Vector3) -> void:
	for hub in [false,true]:
		var mesh := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.radial_segments = 12
		cylinder.rings = 0
		cylinder.top_radius = 0.18 if hub else 0.33
		cylinder.bottom_radius = cylinder.top_radius
		cylinder.height = 0.025 if hub else 0.18
		mesh.mesh = cylinder
		mesh.position = at + Vector3(signf(at.x) * (0.105 if hub else 0),0,0)
		# Exact quarter turn keeps the tire contact plane at y=0 after batching.
		mesh.basis = Basis(Vector3.UP, Vector3.LEFT, Vector3.BACK)
		mesh.material_override = Materials.get_material("metal" if hub else "rubber", STEEL if hub else TRIM)
		parent.add_child(mesh)


func _top(tile: int, w: float, y: float, front: float, rear: float, tint := Color.WHITE) -> void:
	_panel(tile, Vector3(-w,y,front),Vector3(w,y,front),Vector3(w,y,rear),Vector3(-w,y,rear), tint)


func _side(tile: int, x: float, low: float, high: float, front: float, rear: float) -> void:
	var a := front if x > 0 else rear
	var b := rear if x > 0 else front
	_panel(tile, Vector3(x,low,a),Vector3(x,low,b),Vector3(x,high,b),Vector3(x,high,a))


# Eight 256x128 tiles with an eight-pixel gutter. Vertex tint keeps all
# vehicle liveries on one material without changing the shared CityMaterials.
func _panel(tile: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint := Color.WHITE) -> void:
	var origin := Vector2(tile%2*256+8,floori(tile/2.0)*128+8)
	var uv := [Vector2(0,112),Vector2(240,112),Vector2(240,0),Vector2.ZERO]
	if tile > Tile.WINDOW and tint == Color.WHITE:
		tint = paint
	for i in [0,1,2,0,2,3]:
		panels.set_color(tint)
		panels.set_uv((origin+uv[i])/512.0)
		panels.add_vertex([a,b,c,d][i])


func _finish_panels() -> void:
	if not panel_material:
		panel_material = Materials.get_material("car_paint", Color.WHITE).duplicate()
		panel_material.albedo_texture = ATLAS
		panel_material.uv1_triplanar = false
		panel_material.uv1_scale = Vector3.ONE
		panel_material.vertex_color_use_as_albedo = true
		panel_material.vertex_color_is_srgb = true
	panels.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = panels.commit()
	mesh.material_override = panel_material
	parent.add_child(mesh)


# Original prop helpers are also called directly by ParkedVehicle.
func box(size: Vector3, at: Vector3, kind: String, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.position = at
	mesh.material_override = Materials.get_material(kind, color)
	parent.add_child(mesh)

func quad(points: Array, kind: String, color: Color) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in [0,1,2,0,2,3]:
		surface.set_uv([Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)][index])
		surface.add_vertex(points[index])
	surface.generate_normals()
	# Keep these faces when CityMeshBatch joins them with indexed BoxMesh parts.
	surface.index()
	var mesh := MeshInstance3D.new()
	mesh.mesh = surface.commit()
	mesh.material_override = Materials.get_material(kind, color)
	parent.add_child(mesh)

func cabin(width: float, front: float, rear: float, roof_front: float, roof_rear: float, height: float) -> void:
	var w := width * 0.5
	var r := width * 0.43
	var dark := Color("344648")
	quad([Vector3(-w,0.94,front),Vector3(w,0.94,front),Vector3(r,height,roof_front),Vector3(-r,height,roof_front)], "glass", dark)
	quad([Vector3(w,0.94,rear),Vector3(-w,0.94,rear),Vector3(-r,height,roof_rear),Vector3(r,height,roof_rear)], "glass", dark)
	quad([Vector3(-r,height,roof_front),Vector3(r,height,roof_front),Vector3(r,height,roof_rear),Vector3(-r,height,roof_rear)], "car_paint", paint)
	for side in [-1,1]:
		# Side glass sits inside simple pillars; no extra texture assets.
		quad([Vector3(side*w,0.96,front),Vector3(side*w,0.96,rear),Vector3(side*r,height,roof_rear),Vector3(side*r,height,roof_front)] if side > 0 else [Vector3(side*w,0.96,rear),Vector3(side*w,0.96,front),Vector3(side*r,height,roof_front),Vector3(side*r,height,roof_rear)], "glass", dark)
		box(Vector3(0.07, 0.48, 0.065), Vector3(side * r, 1.22, (roof_front+roof_rear)*0.5), "car_paint", paint)

func wheel(at: Vector3) -> void:
	for hub in [false,true]:
		var mesh := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.radial_segments = 8
		cylinder.top_radius = 0.16 if hub else 0.33
		cylinder.bottom_radius = cylinder.top_radius
		cylinder.height = 0.025 if hub else 0.18
		mesh.mesh = cylinder
		mesh.position = at + Vector3(signf(at.x) * (0.105 if hub else 0),0,0)
		mesh.rotation.z = PI / 2
		mesh.material_override = Materials.get_material("metal" if hub else "rubber", Color("777c73") if hub else Color("252c29"))
		parent.add_child(mesh)
