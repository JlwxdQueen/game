extends StaticBody3D

@export_enum("Sedan", "Hatchback", "Wagon", "Delivery van") var model := 0
@export var paint := Color("596761")
const Visual = preload("res://scripts/presentation/vehicle_visual.gd")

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
	Visual.new(self, paint).build(model, width, length)


# Keep the existing prop helpers callable for scene scripts.
func box(size: Vector3, at: Vector3, kind: String, color: Color) -> void:
	Visual.new(self, paint).box(size, at, kind, color)


func quad(points: Array, kind: String, color: Color) -> void:
	Visual.new(self, paint).quad(points, kind, color)


func cabin(width: float, front: float, rear: float, roof_front: float, roof_rear: float, height: float) -> void:
	Visual.new(self, paint).cabin(width, front, rear, roof_front, roof_rear, height)


func wheel(at: Vector3) -> void:
	Visual.new(self, paint).wheel(at)
