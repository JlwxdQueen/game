extends Node3D

const Visual = preload("res://scripts/presentation/vehicle_visual.gd")


func _init(paint := Color("596761")) -> void:
	Visual.new(self, paint).build(0, 1.8, 4.3)


func _ready() -> void:
	# The mobile view never enters the parked decoration group.
	var parts: Array[MeshInstance3D] = []
	parts.assign(find_children("*", "MeshInstance3D", true, false))
	preload("res://scripts/city_mesh_batch.gd").merge(self, parts)


func pose(at: Vector3, tangent: Vector3) -> void:
	position = at
	if not tangent.is_zero_approx():
		basis = Basis.looking_at(tangent)
