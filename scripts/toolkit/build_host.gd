extends Node3D
# Adapter for existing builders. Never scans or changes the live editor tree.
func block(title: String, size: Vector3, at: Vector3, color: Color, solid: bool = true) -> Node3D:
	return preload("res://scripts/presentation/primitive_factory.gd").block(self,title,size,at,color,solid)
