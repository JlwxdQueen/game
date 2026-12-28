extends RefCounted

# Shared by the district and character lab; no session/UI side effects.
const Player = preload("res://scripts/player.gd")
const Car = preload("res://scripts/car.gd")
const CAR_EXITS := [Vector3(2.1, 0.15, 0), Vector3(-2.1, 0.15, 0), Vector3(0, 0.15, 3.35), Vector3(0, 0.15, -3.35)]
const ENTER_DISTANCE := 3.6
const EXIT_MAX_KMH := 5

enum ExitResult { EXITED, TOO_FAST, NO_SPACE }


static func can_enter(player: Player, car: Car) -> bool:
	return player.global_position.distance_to(car.global_position) < ENTER_DISTANCE


static func try_enter(player: Player, car: Car) -> bool:
	if not can_enter(player, car):
		return false
	player.set_driving(true)
	car.occupied = true
	car.block_held_movement()
	return true


static func try_exit(player: Player, car: Car) -> ExitResult:
	if car.speed_kmh() > EXIT_MAX_KMH:
		return ExitResult.TOO_FAST
	for offset in CAR_EXITS:
		var candidate: Vector3 = car.global_position + car.global_transform.basis * offset
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = player.body_shape
		query.transform = Transform3D(Basis.IDENTITY, candidate + Vector3(0, 0.85, 0))
		query.exclude = [player.get_rid()]
		if player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			player.global_position = candidate
			player.set_driving(false)
			car.occupied = false
			return ExitResult.EXITED
	return ExitResult.NO_SPACE
