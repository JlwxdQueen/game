extends Node3D

const Primitive = preload("res://scripts/presentation/primitive_factory.gd")
const STRIDE := 1.2
var _feet: Array[Node3D] = []
var _phase := 0.0


func _init() -> void:
	Primitive.block(self, "Coat", Vector3(0.65, 1.05, 0.42), Vector3.UP * 0.85, Color("536367"), false)
	Primitive.block(self, "Head", Vector3.ONE * 0.46, Vector3.UP * 1.6, Color("b29b7b"), false)
	for side in [-1, 1]:
		var label := "LeftFoot" if side < 0 else "RightFoot"
		_feet.append(Primitive.block(self, label, Vector3(0.23, 0.34, 0.29),
			Vector3(side * 0.19, 0.17, 0), Color("39494d"), false))


func pose(at: Vector3, tangent: Vector3, moved: float) -> void:
	position = at
	if not tangent.is_zero_approx():
		basis = Basis.looking_at(tangent)
	_phase = fposmod(_phase + moved * TAU / STRIDE, TAU)
	for i in 2:
		var angle := _phase + i * PI
		_feet[i].position.z = 0.18 * cos(angle)
		_feet[i].position.y = 0.17 + 0.075 * maxf(0, sin(angle))
