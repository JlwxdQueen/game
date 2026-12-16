extends SceneTree

const Positions = preload("res://tests/test_positions.gd")

# Run: Godot --headless --path . --script res://tests/pistol_smoke.gd
var world: Node3D
var failures := 0
var last_endpoint := Vector3.ZERO


func _initialize() -> void:
	call_deferred("run_checks")


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func check(condition: bool, message: String) -> void:
	print(("PASS: " if condition else "FAIL: ") + message)
	if not condition:
		failures += 1


func set_paused() -> void:
	var event := InputEventAction.new()
	event.action = "pause_game"
	event.pressed = true
	world._unhandled_input(event)


func run_checks() -> void:
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	world.begin_turn()
	await frames(5)
	# Use deterministic world-space aiming rather than the desktop mouse.
	world.player.camera = null
	var gun: Node3D = world.player.pistol
	gun.fired.connect(func(_origin: Vector3, endpoint: Vector3, _hit: bool) -> void: last_endpoint = endpoint)
	check(gun.magazine == 8 and gun.reserve == 24, "initial finite ammo: 8 + 24")
	world.player.look_at(Vector3(world.target.position.x, world.player.position.y, world.target.position.z))
	check(gun.try_fire(), "first shot accepted")
	check(gun.magazine == 7 and world.target.hits == 1 and world.target.health == 75, "shot consumes one round and damages target")
	check(not gun.try_fire() and gun.magazine == 7, "cooldown prevents duplicate shots")
	check(gun.try_reload(), "partial magazine can reload")
	check(not gun.try_fire() and gun.magazine == 7 and gun.reserve == 24, "cannot shoot or receive ammo before reload finishes")
	var remaining: float = gun.reload_remaining
	set_paused()
	await frames(90)
	check(gun.reload_remaining == remaining, "pause freezes reload")
	set_paused()
	await frames(80)
	check(gun.magazine == 8 and gun.reserve == 23, "partial reload preserves unspent rounds")
	check(not gun.try_reload(), "full magazine cannot reload")
	while gun.magazine > 0:
		gun.try_fire()
		await frames(16)
	check(not gun.try_fire() and gun.magazine == 0, "empty magazine cannot fire")
	await frames(90)
	check(gun.magazine == 0 and gun.reserve == 23, "empty magazine does not reload automatically")
	while gun.reserve > 0:
		gun.try_reload()
		await frames(80)
		if gun.reserve == 0:
			check(gun.magazine == 7, "last reload loads only remaining reserve")
		while gun.magazine > 0:
			gun.try_fire()
			await frames(16)
	check(gun.magazine == 0 and gun.reserve == 0 and not gun.try_reload() and not gun.try_fire(), "total ammunition can run out")
	world.reset_positions()
	world.begin_turn()
	check(gun.magazine == 8 and gun.reserve == 24 and world.target.hits == 0, "test reset restores ammo and target")
	# Muzzle extends beyond the near wall, but the shot must still hit that wall.
	world.player.position = Positions.WALL_NEAR
	world.target.position = Positions.WALL_BACK
	world.player.look_at(Positions.WALL_BACK)
	await frames(3)
	gun.try_fire()
	check(world.target.hits == 0 and last_endpoint.z <= Positions.WALL_FACE_Z + 0.01, "wall stops shot even when the barrel extends through it")
	await frames(16)
	world.player.position = Positions.CLEAR_PLAYER
	world.target.position = Positions.CLEAR_ENEMY
	world.player.look_at(Positions.CLEAR_ENEMY)
	world.target.reset_target()
	await frames(3)
	for i in 4:
		gun.try_fire()
		await frames(16)
	check(world.target.health == 0 and world.target.knockdowns == 1, "four hits knock down target")
	await frames(125)
	check(world.target.health == 100 and world.target.hits == 4, "target recovers without erasing hit count")
	gun.try_reload()
	var ammo_before: int = gun.magazine + gun.reserve
	world.player.set_driving(true)
	world.car.occupied = true
	check(gun.reload_remaining == 0 and gun.magazine + gun.reserve == ammo_before, "entering car cancels reload without losing ammo")
	check(not gun.try_fire() and not gun.try_reload(), "no shooting or reload inside car")
	print("CHECKS COMPLETE; failures=", failures)
	world.queue_free()
	await process_frame
	quit(failures)
