extends Resource
## Driving per-session configuration. Angles exposed in degrees.
# name, label, default, min, max, step
const FIELDS := [
	["drive_smoothing", "Машина · сглаживание", 5.0, 1.0, 12.0, 0.5],
	["drive_rate", "Машина · град/с", 100.0, 30.0, 180.0, 5.0],
	["deadband", "Машина · мёртвая зона, град", 6.0, 0.0, 15.0, 1.0],
	["confirm", "Машина · подтверждение, с", 0.18, 0.0, 0.5, 0.01],
	["drive_enter", "Машина · вход, м/с", 2.0, 0.1, 10.0, 0.1],
	["drive_exit", "Машина · выход, м/с", 0.8, 0.0, 9.9, 0.1],
	["correction_weight", "Поправка скорости · вес", 0.25, 0.0, 0.5, 0.05],
	["correction_cap", "Поправка · град", 15.0, 0.0, 30.0, 1.0],
	["lead_seconds", "Упреждение · с", 0.8, 0.0, 0.8, 0.05],
	["lead_max", "Упреждение · м", 8.0, 0.0, 8.0, 0.25],
	["lead_reverse_max", "Задний ход · м", 3.0, 0.0, 8.0, 0.25],
	["lead_smoothing", "Упреждение · сглаживание", 5.0, 1.0, 12.0, 0.5],
	["lead_rate", "Упреждение · м/с", 12.0, 1.0, 25.0, 1.0],
]
@export var drive_smoothing := 5.0
@export var drive_rate := 100.0
@export var deadband := 6.0
@export var confirm := 0.18
@export var drive_enter := 2.0
@export var drive_exit := 0.8
@export var correction_weight := 0.25
@export var correction_cap := 15.0
@export var lead_seconds := 0.8
@export var lead_max := 8.0
@export var lead_reverse_max := 3.0
@export var lead_smoothing := 5.0
@export var lead_rate := 12.0



func validate() -> void:
	for field in FIELDS:
		var value: float = get(field[0])
		set(field[0], clampf(value, field[3], field[4]) if is_finite(value) else field[2])
	drive_exit = minf(drive_exit, drive_enter - 0.1)
	lead_reverse_max = minf(lead_reverse_max, lead_max)
