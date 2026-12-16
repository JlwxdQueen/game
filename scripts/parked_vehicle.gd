extends StaticBody3D

@export_enum("Sedan", "Hatchback", "Wagon", "Delivery van") var model := 0
@export var paint := Color("596761")
const Materials = preload("res://scripts/city_materials.gd")

func _ready() -> void:
	add_to_group("police_obstacle")
	add_to_group("parked_vehicle")
	add_to_group("street_decoration_root")
	set_meta("vehicle_model", model)
	var length := [4.3, 3.6, 4.5, 4.7][model] as float
	var width := 1.8 if model < 3 else 1.88
	var height := 1.55 if model < 3 else 2.15
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, height, length)
	collision.shape = shape
	collision.position.y = height * 0.5
	add_child(collision)
	box(Vector3(width, 0.56, length), Vector3(0, 0.63, 0), "car_paint", paint)
	if model == 3:
		box(Vector3(width * 0.98, 1.35, length * 0.71), Vector3(0, 1.42, 0.55), "car_paint", paint)
		cabin(1.7, -1.65, -0.5, -1.35, -0.7, 1.8)
		for x in [-width * 0.505, width * 0.505]:
			box(Vector3(0.025, 0.035, 2.7), Vector3(x, 1.0, 0.55), "metal", paint.darkened(0.35))
		box(Vector3(0.045, 1.0, 0.02), Vector3(0, 1.35, length * 0.5 + 0.015), "metal", paint.darkened(0.35))
	else:
		var rear := 0.95 if model == 0 else (1.45 if model == 2 else 1.15)
		cabin(1.62, -1.05, rear, -0.62, rear - 0.25, 1.5 if model != 2 else 1.62)
		# Side rubbing strips and distinct bumpers establish the old-car silhouettes.
		for x in [-width * 0.505, width * 0.505]:
			box(Vector3(0.035, 0.045, length * 0.8), Vector3(x, 0.74, 0), "rubber", Color("39433f"))
	for side in [-1, 1]:
		for z in [-length * 0.3, length * 0.31]:
			wheel(Vector3(side * (width * 0.5 + 0.025), 0.34, z))
		box(Vector3(0.42, 0.17, 0.045), Vector3(side * 0.58, 0.75, -length * 0.5 - 0.025), "plain", Color("b9b399"))
		box(Vector3(0.38, 0.16, 0.045), Vector3(side * 0.59, 0.75, length * 0.5 + 0.025), "plain", Color("844b40"))
		box(Vector3(0.19, 0.12, 0.2), Vector3(side * (width * 0.5 + 0.1), 1.08, -0.75), "car_paint", paint)
	for z in [-length * 0.5, length * 0.5]:
		box(Vector3(width * 0.95, 0.14, 0.13), Vector3(0, 0.4, z), "rubber", Color("39443e"))
		box(Vector3(0.42, 0.16, 0.025), Vector3(0, 0.62, z * 1.015), "plain", Color("999983"))

func box(size: Vector3, at: Vector3, kind: String, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.position = at
	mesh.material_override = Materials.get_material(kind, color)
	add_child(mesh)

func quad(points: Array, kind: String, color: Color) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in [0,1,2,0,2,3]:
		surface.set_uv([Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)][index])
		surface.add_vertex(points[index])
	surface.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = surface.commit()
	mesh.material_override = Materials.get_material(kind, color)
	add_child(mesh)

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
		add_child(mesh)
