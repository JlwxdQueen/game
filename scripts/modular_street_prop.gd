extends Node3D

@export_enum("HVAC", "Parking meter", "Vent stack") var variant := 0
const Materials = preload("res://scripts/city_materials.gd")

func _ready() -> void:
	if variant == 0:
		hvac()
	elif variant == 1:
		meter()
	else:
		vent()

func box(size: Vector3, at: Vector3, color: String, kind: String = "metal") -> void:
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.position = at
	mesh.material_override = Materials.get_material(kind, Color(color))
	add_child(mesh)

func hvac() -> void:
	box(Vector3(1.05, 0.65, 0.7), Vector3(0, 0.4, 0), "99978b")
	for x in [-0.38, 0.38]:
		box(Vector3(0.12, 0.12, 0.8), Vector3(x, 0.08, 0), "414b48")
	Materials.panel(self, Vector3(0, 0.4, 0.36), Vector2(1.05, 0.65), "hvac")
	# Repeated grille bars live in one MultiMesh instead of eight separate nodes.
	var repeated := MultiMeshInstance3D.new()
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	var bar := BoxMesh.new()
	bar.size = Vector3(0.8, 0.025, 0.04)
	multi.mesh = bar
	multi.instance_count = 8
	for i in 8:
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, 0.74, -0.25 + i * 0.07)))
	repeated.multimesh = multi
	repeated.material_override = Materials.get_material("plain", Color("3b4240"))
	add_child(repeated)

func meter() -> void:
	box(Vector3(0.1, 1.0, 0.1), Vector3(0, 0.5, 0), "5c6560")
	box(Vector3(0.32, 0.5, 0.23), Vector3(0, 1.25, 0), "727c77")
	box(Vector3(0.22, 0.14, 0.025), Vector3(0, 1.3, 0.13), "243532", "glass")
	box(Vector3(0.11, 0.025, 0.03), Vector3(0, 1.13, 0.14), "1e2926", "plain")
	box(Vector3(0.2, 0.08, 0.18), Vector3(0, 0.04, 0), "525a54")

func vent() -> void:
	box(Vector3(0.7, 0.12, 0.7), Vector3(0, 0.06, 0), "555c56")
	box(Vector3(0.32, 1.35, 0.32), Vector3(0, 0.75, 0), "777f78")
	box(Vector3(0.65, 0.18, 0.65), Vector3(0, 1.45, 0), "515c58")
