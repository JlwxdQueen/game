extends RefCounted

# Exercise the same throttle, brakes and steering actions as the player.
static func drive(world: Node3D, waypoints: Array[Vector3]) -> bool:
	for point in waypoints:
		var arrived := false
		for i in 1800:
			var delta: Vector3 = point - world.car.global_position
			var distance := Vector2(delta.x, delta.z).length()
			var speed: float = world.car.velocity.dot(-world.car.global_transform.basis.z)
			if distance < 2.8 and absf(speed) < 0.6:
				arrived = true
				break
			var desired_yaw := atan2(-delta.x, -delta.z)
			var error := wrapf(desired_yaw - world.car.rotation.y, -PI, PI)
			var target_speed := minf(14.0, maxf(2.0, distance * 0.8))
			if absf(error) > 0.4:
				target_speed = 3.0
			if distance < 2.6:
				target_speed = 0.0
			Input.action_release("move_forward")
			Input.action_release("move_back")
			Input.action_release("move_left")
			Input.action_release("move_right")
			if target_speed > speed + 0.5:
				Input.action_press("move_forward")
			elif speed > target_speed + 0.5:
				Input.action_press("move_back")
			if target_speed > 0.0 and absf(error) > 0.04:
				Input.action_press("move_left" if error > 0 else "move_right")
			await world.get_tree().physics_frame
		for action in ["move_forward", "move_back", "move_left", "move_right"]:
			Input.action_release(action)
		if not arrived:
			print("Drive failed at ", world.car.position, " toward ", point)
			return false
	return true
