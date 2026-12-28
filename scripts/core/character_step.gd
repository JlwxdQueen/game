extends RefCounted

const MAX_RISE := 0.15
const EPSILON := 0.002


## Probe only; do not mutate the body or consume horizontal movement.
## A successful lift is followed by the body's single move_and_slide and floor snap.
static func lift_for(body: CharacterBody3D, motion: Vector3) -> float:
	if not body.is_on_floor() or body.velocity.y > 0.0 or motion.length_squared() <= EPSILON * EPSILON:
		return 0.0
	var from := body.global_transform
	var wall := KinematicCollision3D.new()
	if not body.test_move(from, motion, wall, body.safe_margin, false, 4):
		return 0.0
	var floor_dot := cos(body.floor_max_angle)
	var obstacle: Object
	var top_sample := Vector3.ZERO
	for i in wall.get_collision_count():
		var normal := wall.get_normal(i)
		if normal.dot(motion) >= -0.00001:
			continue
		var collider := wall.get_collider(i)
		var height := wall.get_position(i).y - from.origin.y
		# Do not step onto dynamic bodies, steep/tall walls or a second obstruction.
		if not _static_support(collider) or normal.y >= floor_dot or height <= EPSILON or height > MAX_RISE + EPSILON:
			return 0.0
		if obstacle != null and collider != obstacle:
			return 0.0
		obstacle = collider
		top_sample = wall.get_position(i) - Vector3(normal.x, 0, normal.z).normalized() * 0.02
	if obstacle == null:
		return 0.0

	# A capsule touching a sharp edge reports a curved contact normal rather
	# than the surface's normal. Verify the actual top of this same solid.
	var ray_start := Vector3(top_sample.x, from.origin.y + MAX_RISE + EPSILON, top_sample.z)
	var ray_end := Vector3(top_sample.x, from.origin.y + EPSILON, top_sample.z)
	var query := PhysicsRayQueryParameters3D.create(ray_start, ray_end, body.collision_mask, [body.get_rid()])
	query.hit_from_inside = true
	var top := body.get_world_3d().direct_space_state.intersect_ray(query)
	if top.is_empty() or top.collider != obstacle or top.normal.y < floor_dot:
		return 0.0

	var lift := Vector3.UP * MAX_RISE
	if body.test_move(from, lift, null, body.safe_margin):
		return 0.0
	var raised := from.translated(lift)
	if body.test_move(raised, motion, null, body.safe_margin):
		return 0.0

	var landing := KinematicCollision3D.new()
	if not body.test_move(raised.translated(motion), -lift, landing, body.safe_margin, false, 4):
		return 0.0
	var rise := MAX_RISE + landing.get_travel().y
	if rise <= EPSILON or rise > MAX_RISE + EPSILON:
		return 0.0
	for i in landing.get_collision_count():
		# The obstacle itself must support the capsule on a walkable surface.
		# Crossing a thin barrier and landing on the old ground is not a step.
		if landing.get_collider(i) != obstacle:
			return 0.0
	return MAX_RISE


static func _static_support(collider: Object) -> bool:
	return (collider is StaticBody3D and not collider is AnimatableBody3D
		and collider.constant_linear_velocity.is_zero_approx()
		and collider.constant_angular_velocity.is_zero_approx())
