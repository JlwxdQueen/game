extends Node3D

@export var floors := 3
@export var floor_spacing := 2.8
@export var first_landing := 3.5
@export var width := 3.4
const Materials = preload("res://scripts/city_materials.gd")

func _ready() -> void:
	add_to_group("fire_escape")
	for level in maxi(1, floors - 1):
		var y := first_landing + level * floor_spacing
		landing(y)
		if level > 0:
			flight(y - floor_spacing, y, level % 2 == 0)
	# Retractable lower ladder stops above pavement; it is visual, not a climb system.
	for x in [-0.32, 0.32]:
		box(Vector3(0.055, first_landing - 1.2, 0.055), Vector3(x, (first_landing + 1.2) * 0.5, 0.8))
	for i in 9:
		box(Vector3(0.64, 0.045, 0.045), Vector3(0, 1.3 + i * (first_landing - 1.4) / 8.0, 0.8))

func box(size: Vector3, at: Vector3) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.position = at
	mesh.material_override = Materials.get_material("metal", Color("343b37"))
	add_child(mesh)
	return mesh

func beam(a: Vector3, b: Vector3, thickness: float) -> void:
	var mesh := box(Vector3(thickness, thickness, a.distance_to(b)), (a + b) * 0.5)
	mesh.look_at(to_global(b), Vector3.UP)

func landing(y: float) -> void:
	for z in [0.12, 1.15]:
		box(Vector3(width, 0.09, 0.09), Vector3(0, y, z))
	for x in [-width * 0.5, width * 0.5]:
		box(Vector3(0.09, 0.09, 1.12), Vector3(x, y, 0.64))
		box(Vector3(0.055, 0.88, 0.055), Vector3(x, y + 0.44, 1.15))
		beam(Vector3(x, y - 0.65, 0.02), Vector3(x, y, 1.15), 0.07)
	box(Vector3(width, 0.055, 0.055), Vector3(0, y + 0.9, 1.15))
	for i in 9:
		box(Vector3(0.04, 0.87, 0.04), Vector3(-width * 0.5 + i * width / 8, y + 0.44, 1.15))
	# Grated floor is one repeated mesh per landing.
	var bars := MultiMeshInstance3D.new()
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	var shape := BoxMesh.new()
	shape.size = Vector3(0.055, 0.045, 1.03)
	multi.mesh = shape
	multi.instance_count = 18
	for i in 18:
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(-width * 0.48 + i * width * 0.96 / 17, y, 0.64)))
	bars.multimesh = multi
	bars.material_override = Materials.get_material("metal", Color("343b37"))
	add_child(bars)

func flight(low: float, high: float, reverse: bool) -> void:
	var direction := -1.0 if reverse else 1.0
	var start := -1.3 * direction
	var end := 1.3 * direction
	for z in [0.19, 1.02]:
		beam(Vector3(start, low, z), Vector3(end, high, z), 0.075)
		beam(Vector3(start, low + 0.85, z), Vector3(end, high + 0.85, z), 0.045)
	for i in 16:
		var t := i / 15.0
		var x := lerpf(start, end, t)
		var y := lerpf(low, high, t)
		box(Vector3(0.23, 0.055, 0.86), Vector3(x, y, 0.6))
		if i % 3 == 0:
			for z in [0.19, 1.02]:
				box(Vector3(0.035, 0.85, 0.035), Vector3(x, y + 0.43, z))
