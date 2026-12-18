extends "res://scripts/presentation/vehicle_visual.gd"

enum { CAB = 4, SUV, PICKUP, STEP_VAN }

# Collision follows the body, excluding mirrors, roof furniture and bumper lips.
const BODIES = {
	CAB: Vector3(1.96, 1.48, 5.34),
	SUV: Vector3(2.0, 1.79, 4.76),
	PICKUP: Vector3(2.04, 1.81, 5.52),
	STEP_VAN: Vector3(2.22, 2.82, 6.16),
}


func build(model: int, width: float, length: float) -> void:
	panels.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := width * 0.5
	var end := length * 0.5
	var belt := 0.91 if model == CAB else 1.13
	var nose := -end + 0.06
	var tail := end - 0.06
	var deck := 0.61 if model == PICKUP else belt
	_body(w, nose, tail, deck)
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
	_hood(w, belt, nose, hood_end[model])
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
