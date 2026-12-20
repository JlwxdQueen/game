extends "res://scripts/reference_street.gd"
var target: Node3D
func building_near(_at: Vector3) -> Node3D:
	return target

# No intermediate rings on straight-sided Toolkit metalwork.
func tube(parent: Node3D, at: Vector3, radius: float, height: float, tint: String, top := -1.0) -> MeshInstance3D:
	var part := cylinder(parent,at,radius,height,tint,top)
	part.mesh.rings = 0
	return part
