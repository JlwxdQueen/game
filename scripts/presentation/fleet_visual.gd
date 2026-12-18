extends "res://scripts/presentation/vehicle_visual.gd"

enum { CAB = 4, SUV, PICKUP, STEP_VAN }

# Collision follows the body, excluding mirrors, roof furniture and bumper lips.
const BODIES = {
	CAB: Vector3(1.96, 1.48, 5.34),
	SUV: Vector3(2.0, 1.79, 4.76),
	PICKUP: Vector3(2.04, 1.81, 5.52),
	STEP_VAN: Vector3(2.22, 2.82, 6.16),
}
const TRIM = Color("29312f")
const GLASS = Color("334449")
const STEEL = Color("777c73")
const IVORY = Color("cec6a6")


enum Tile { WINDSHIELD, WINDOW, HOOD, ROOF, DOOR, CHECKER, RIBS, FREIGHT }
const ATLAS = preload("res://assets/textures/fleet_panels.png")
static var panel_material: StandardMaterial3D
var panels := SurfaceTool.new()


func build(model: int, width: float, length: float) -> void:
	panels.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := width * 0.5
	var end := length * 0.5
	var belt := 0.91 if model == CAB else 1.13
	var nose := -end + 0.06
	var tail := end - 0.06
	var deck := 0.61 if model == PICKUP else belt
	var lower := _ring(w - 0.06, 0.32, nose, tail)
	var waist := _ring(w, deck - 0.14, nose, tail)
	var upper := _ring(w - 0.06, deck, nose + 0.06, tail - 0.06)
	_join(lower, waist)
	_join(waist, upper)
	_cap(upper)
	match model:
		CAB:
			_cabin(0.86, belt, -1.42, 1.61, 0.69, 1.49, -0.65, 0.94, [0.12])
			box(Vector3(0.52,0.07,1.05), Vector3(0,1.55,0.15), "rubber", TRIM)
			box(Vector3(0.33,0.23,0.94), Vector3(0,1.70,0.15), "plain", IVORY)
			for side in [-1,1]:
				for i in 5:
					box(Vector3(0.025,0.09,0.12), Vector3(side*0.17,1.7,-0.17+i*0.16), "rubber", TRIM)
		SUV:
			_cabin(0.91, belt, -1.35, 2.17, 0.79, 1.78, -0.78, 2.03, [0.18,1.12])
			for side in [-1,1]:
				box(Vector3(0.07,0.10,2.48), Vector3(side*0.68,1.855,0.64), "rubber", TRIM)
			for z in [-0.29,1.48]:
				box(Vector3(1.36,0.055,0.085), Vector3(0,1.87,z), "rubber", TRIM)
			box(Vector3(0.83,0.02,0.64), Vector3(0,1.83,0.20), "glass", GLASS)
		PICKUP:
			box(Vector3(1.95,0.54,3.08), Vector3(0,0.86,-1.16), "car_paint", paint)
			_cabin(0.94, belt, -1.53, 0.36, 0.80, 1.79, -0.96, 0.27, [])
			_bed()
		STEP_VAN:
			_delivery()
	var hood_end := {CAB:-1.42, SUV:-1.35, PICKUP:-1.53, STEP_VAN:-2.61}
	var hood_width := w-0.18
	var y := belt+0.009
	var back: float = hood_end[model]
	_panel(Tile.HOOD, Vector3(hood_width,y,back),Vector3(-hood_width,y,back),
		Vector3(-hood_width,y,nose+0.14),Vector3(hood_width,y,nose+0.14))
	if model == CAB:
		_top(Tile.ROOF, 0.79, belt+0.009, 1.62, tail-0.14)
	for side in [-1,1]:
		var x: float = side*(w+0.004)
		if model == STEP_VAN:
			_side(Tile.DOOR, side*1.114, 0.53, 1.12, -2.57, -1.23)
			_side(Tile.ROOF, side*1.114, 0.56, 1.12, -1.22, 2.85)
			_side(Tile.FREIGHT, side*1.084, 1.14, 2.81, -1.22, 2.98)
		elif model == PICKUP:
			_side(Tile.DOOR, side*0.98, 0.57, 1.12, -1.28, 0.32)
		else:
			var tile := Tile.CHECKER if model == CAB else Tile.DOOR
			_side(tile, x, 0.47, belt-0.09, -1.16, 0.14)
			_side(tile, x, 0.47, belt-0.09, 0.15, 1.16)
	if model == PICKUP:
		_top(Tile.RIBS, 0.61, 0.675, 0.86, 2.49, Color("4a4b46"))
	_finish_panels()
	var axle := {CAB:1.47, SUV:1.45, PICKUP:1.69, STEP_VAN:1.91}
	for side in [-1,1]:
		for z in [-axle[model], axle[model]]:
			_wheel(Vector3(side*(w-0.045),0.33,z))
		box(Vector3(0.17,0.13,0.18), Vector3(side*w,belt+0.12,-1.91 if model == STEP_VAN else -0.99), "rubber", TRIM)
		box(Vector3(0.025,0.07,length*0.84), Vector3(side*(w-0.02),deck-0.19,0), "rubber", TRIM)
		box(Vector3(width-0.13,0.16,0.17), Vector3(0,0.41,side*(end-0.02)), "rubber", TRIM)
		box(Vector3(0.38,0.16,0.04), Vector3(0,0.58,side*(end-0.05)), "plain", IVORY)
		box(Vector3(0.42,0.18,0.10), Vector3(side*0.64,belt-0.2,nose), "plain", IVORY)
		box(Vector3(0.22,0.26,0.10), Vector3(side*(w-0.26),belt-0.24,tail), "plain", Color("963e32"))
	box(Vector3(0.76,0.18,0.08), Vector3(0,belt-0.18,nose), "rubber", TRIM)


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
		mesh.rotation.z = PI / 2
		mesh.material_override = Materials.get_material("metal" if hub else "rubber", STEEL if hub else TRIM)
		parent.add_child(mesh)


func _bed() -> void:
	box(Vector3(1.78,0.06,2.11), Vector3(0,0.64,1.48), "rubber", TRIM)
	for side in [-1,1]:
		box(Vector3(0.16,0.54,2.24), Vector3(side*0.9,0.86,1.5), "car_paint", paint)
		box(Vector3(0.22,0.23,0.81), Vector3(side*0.74,0.76,1.69), "rubber", TRIM)
	box(Vector3(1.80,0.54,0.20), Vector3(0,0.86,2.6), "car_paint", paint)
	box(Vector3(1.69,0.4,0.42), Vector3(0,0.87,0.63), "metal", STEEL)


func _delivery() -> void:
	box(Vector3(2.07,0.64,0.47), Vector3(0,0.79,-2.77), "car_paint", paint)
	box(Vector3(0.92,0.055,0.09), Vector3(0,0.81,-3.04), "metal", STEEL)
	for x in [-0.88,-0.23,0.0,0.23,0.88]:
		box(Vector3(0.105,0.09,0.08), Vector3(x,2.77,-2.50), "car_paint", Color("cc852f"))
	_top(Tile.RIBS, 0.95, 2.83, -1.21, 2.97)
	_top(Tile.ROOF, 0.98, 2.83, -2.46, -1.23)
	_cabin(1.02,1.13,-2.61,-1.08,0.98,2.58,-2.37,-1.10,[])
	box(Vector3(2.16,1.7,4.22), Vector3(0,1.97,0.88), "car_paint", paint)
	box(Vector3(2.14,0.22,1.41), Vector3(0,2.71,-1.79), "car_paint", paint)
	for side in [-1,1]:
		box(Vector3(0.06,0.055,4.09), Vector3(side*0.99,2.84,0.88), "metal", STEEL)
	for z in [-0.45,1.85]:
		box(Vector3(0.65,0.10,0.54), Vector3(0,2.87,z), "metal", STEEL)
	_panel(Tile.RIBS, Vector3(0.85,1.1,3.03),Vector3(-0.85,1.1,3.03),Vector3(-0.85,2.68,3.03),Vector3(0.85,2.68,3.03))
	box(Vector3(1.78,1.64,0.05), Vector3(0,1.89,3.0), "metal", STEEL)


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
