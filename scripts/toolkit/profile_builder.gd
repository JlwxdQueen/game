extends "res://scripts/district_builder.gd"
var include_tank := true
func water_tank(parent: Node3D, at: Vector3) -> void:
	if include_tank: super.water_tank(parent,at)
