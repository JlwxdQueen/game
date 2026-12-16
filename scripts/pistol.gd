extends Node3D

signal shot_committed
signal fired(origin: Vector3, endpoint: Vector3, hit_target: bool)
signal feedback(message: String)

const MAGAZINE_SIZE := 8
const STARTING_RESERVE := 24
const RELOAD_SECONDS := 1.2
const SHOT_INTERVAL := 0.24
const RANGE := 55.0
const DAMAGE := 25
const SHOT_HEIGHT := 1.05

var magazine := MAGAZINE_SIZE
var reserve := STARTING_RESERVE
var reload_remaining := 0.0
var cooldown := 0.0
var flash_remaining := 0.0
var shot_requested := false
var actor: CharacterBody3D
var flash: MeshInstance3D


func _ready() -> void:
	actor = get_parent() as CharacterBody3D
	name = "Pistol"
	add_box(Vector3(0.18, 0.16, 0.57), Vector3(0, SHOT_HEIGHT, -0.5), Color("26313d"))
	add_box(Vector3(0.14, 0.26, 0.17), Vector3(0, 0.91, -0.32), Color("151c25"))
	flash = add_box(Vector3(0.19, 0.19, 0.29), Vector3(0, SHOT_HEIGHT, -0.94), Color("ffda72"))
	var material := flash.material_override as StandardMaterial3D
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash.visible = false


func add_box(size: Vector3, offset: Vector3, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material_override = material
	mesh.position = offset
	add_child(mesh)
	return mesh


func tick(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	flash_remaining = maxf(0.0, flash_remaining - delta)
	flash.visible = flash_remaining > 0.0
	position.z = move_toward(position.z, 0.0, delta * 0.7)
	if reload_remaining > 0.0:
		reload_remaining = maxf(0.0, reload_remaining - delta)
		if reload_remaining == 0.0:
			var loaded := mini(MAGAZINE_SIZE - magazine, reserve)
			magazine += loaded
			reserve -= loaded
	if shot_requested:
		shot_requested = false
		try_fire()


func request_fire() -> void:
	# Resolve the shot in the physics tick, after the player aims at the cursor.
	shot_requested = true


func try_fire() -> bool:
	if actor.dead or actor.driving or reload_remaining > 0.0 or cooldown > 0.0:
		return false
	if magazine == 0:
		feedback.emit("Магазин пуст — R для перезарядки" if reserve > 0 else "Патроны закончились · Backspace — сброс теста")
		return false
	magazine -= 1
	cooldown = SHOT_INTERVAL
	flash_remaining = 0.055
	flash.visible = true
	position.z = 0.07
	var direction := -actor.global_transform.basis.z
	# Start inside the player's body, not beyond the muzzle: a wall touching the
	# player must still stop the shot even if the visual barrel clips through it.
	var origin := actor.global_position + Vector3.UP * SHOT_HEIGHT
	var endpoint := origin + direction * RANGE
	var query := PhysicsRayQueryParameters3D.create(origin, endpoint)
	query.exclude = [actor.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	shot_committed.emit()
	var hit_target := false
	if not hit.is_empty():
		endpoint = hit.position
		if hit.collider.has_method("take_damage"):
			hit.collider.take_damage(DAMAGE)
			hit_target = true
	var muzzle := origin + direction * 0.82
	if origin.distance_to(endpoint) < 0.82:
		muzzle = origin
	fired.emit(muzzle, endpoint, hit_target)
	return true


func try_reload() -> bool:
	if actor.dead or actor.driving or reload_remaining > 0.0:
		return false
	if magazine == MAGAZINE_SIZE:
		feedback.emit("Магазин уже полный")
		return false
	if reserve == 0:
		feedback.emit("Запасных патронов нет")
		return false
	reload_remaining = RELOAD_SECONDS
	shot_requested = false
	return true


func cancel_reload() -> void:
	# Ammo is transferred only when reloading completes, so cancellation loses none.
	reload_remaining = 0.0
	shot_requested = false


func reset_ammo() -> void:
	magazine = MAGAZINE_SIZE
	reserve = STARTING_RESERVE
	reload_remaining = 0.0
	cooldown = 0.0
	flash_remaining = 0.0
	shot_requested = false
	flash.visible = false
	position = Vector3.ZERO
