extends RefCounted

## Computes horizontal velocity (Vector2.x = world X, Vector2.y = world Z).
## The body owns gravity, collision response and the actual movement.
static func step(current: Vector2, desired: Vector2, speed_limit: float,
		acceleration: float, braking: float, delta: float) -> Vector2:
	var target := desired.limit_length(1.0) * speed_limit
	# Release, a lower speed target (e.g. Shift release) and reversal brake
	# immediately. Other direction changes use the acceleration budget.
	var slowing := target.length_squared() < current.length_squared() or current.dot(target) < 0.0
	var rate := braking if slowing else acceleration
	return current.move_toward(target, rate * delta)

## Screen X right, screen Y down; return the equivalent normalized XZ
## direction from the applied camera's horizontal right axis.
static func screen_to_world(input: Vector2, camera_basis: Basis) -> Vector2:
	var right := Vector2(camera_basis.x.x, camera_basis.x.z)
	if right.length_squared() < 0.000001:
		return input
	right = right.normalized()
	var back := Vector2(-right.y, right.x)
	return right * input.x + back * input.y
