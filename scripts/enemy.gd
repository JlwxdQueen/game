extends CharacterBody3D

signal fired(origin: Vector3, endpoint: Vector3, hit_player: bool)
signal defeated

const MAX_HEALTH := 100
const DETECTION_DISTANCE := 11.5
const SHOOT_DISTANCE := 8.5
const MOVE_SPEED := 3.2
const AIM_SECONDS := 0.65
const SHOT_PAUSE := 0.65
const RELOAD_SECONDS := 1.7
const MAGAZINE_SIZE := 6
const DAMAGE := 20
const SHOT_HEIGHT := 1.05
const Navigation = preload("res://scripts/core/enemy_navigation.gd")

var player: CharacterBody3D
var health := MAX_HEALTH
var dead := false
var alerted := false
var aiming := false
var aim_remaining := 0.0
var cooldown := 0.0
var reload_remaining := 0.0
var magazine := MAGAZINE_SIZE
var flash_remaining := 0.0
var hurt_remaining := 0.0
var locked_aim := Vector3.ZERO
var model: Node3D
var body_material: StandardMaterial3D
var flash: MeshInstance3D
var aim_line: MeshInstance3D
var last_seen := Vector3.ZERO
var has_last_seen := false
var navigation := Navigation.new()


func _ready() -> void:
	name = "Enemy"
	floor_snap_length = 0.3
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.36
	shape.height = 1.7
	collider.shape = shape
	collider.position.y = 0.85
	add_child(collider)
	model = Node3D.new()
	add_child(model)
	var body := add_box(Vector3(0.7, 1.1, 0.46), Vector3(0, 0.85, 0), Color("795246"))
	body_material = body.material_override as StandardMaterial3D
	add_box(Vector3(0.46, 0.46, 0.46), Vector3(0, 1.6, 0), Color("a68d70"))
	for x in [-0.19, 0.19]:
		add_box(Vector3(0.24, 0.34, 0.3), Vector3(x, 0.22, 0), Color("3f4746"))
	add_box(Vector3(0.18, 0.17, 0.6), Vector3(0, SHOT_HEIGHT, -0.5), Color("272e38"))
	flash = add_box(Vector3(0.22, 0.22, 0.3), Vector3(0, SHOT_HEIGHT, -0.95), Color("ffd07a"))
	flash.visible = false
	aim_line = MeshInstance3D.new()
	var line_mesh := BoxMesh.new()
	line_mesh.size = Vector3(0.035, 0.025, 1)
	aim_line.mesh = line_mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("f78849")
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aim_line.material_override = material
	add_child(aim_line)
	aim_line.visible = false


func add_box(size: Vector3, offset: Vector3, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	material.albedo_texture = load("res://assets/textures/ps2/fabric.png")
	material.uv1_triplanar = true
	mesh.material_override = material
	mesh.position = offset
	model.add_child(mesh)
	return mesh


func _physics_process(delta: float) -> void:
	if dead:
		return
	cooldown = maxf(0.0, cooldown - delta)
	flash_remaining = maxf(0.0, flash_remaining - delta)
	hurt_remaining = maxf(0.0, hurt_remaining - delta)
	flash.visible = flash_remaining > 0.0
	body_material.albedo_color = Color("ffe3c3") if hurt_remaining > 0 else Color("795246")
	if reload_remaining > 0.0:
		reload_remaining = maxf(0.0, reload_remaining - delta)
		if reload_remaining == 0.0:
			magazine = MAGAZINE_SIZE
	velocity.x = 0.0
	velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= 24 * delta
	else:
		velocity.y = -0.1
	if player == null or player.dead or player.driving:
		cancel_aim()
		move_and_slide()
		return
	var distance := global_position.distance_to(player.global_position)
	var can_see := has_line_of_sight()
	if not alerted and distance <= DETECTION_DISTANCE and can_see:
		alerted = true
	if not alerted:
		cancel_aim()
		move_and_slide()
		return
	if can_see and distance <= 25.0:
		last_seen = player.global_position
		has_last_seen = true
		navigation.clear()
	else:
		cancel_aim()
		if has_last_seen:
			var direction: Vector3 = navigation.direction(self, last_seen, player, delta)
			velocity.x = direction.x * MOVE_SPEED
			velocity.z = direction.z * MOVE_SPEED
			if direction != Vector3.ZERO:
				look_at(global_position + direction, Vector3.UP)
		move_and_slide()
		return
	if not aiming:
		var facing := player.global_position
		facing.y = global_position.y
		if global_position.distance_squared_to(facing) > 0.01:
			look_at(facing, Vector3.UP)
	if distance > SHOOT_DISTANCE:
		cancel_aim()
		var direction := global_position.direction_to(player.global_position)
		velocity.x = direction.x * MOVE_SPEED
		velocity.z = direction.z * MOVE_SPEED
	elif reload_remaining == 0.0 and cooldown == 0.0:
		if magazine == 0:
			reload_remaining = RELOAD_SECONDS
		elif not aiming:
			aiming = true
			aim_remaining = AIM_SECONDS
			# Lock the aim before firing, giving the player time to dodge.
			locked_aim = player.global_position + Vector3.UP * SHOT_HEIGHT
		else:
			aim_remaining -= delta
			update_aim_line()
			if aim_remaining <= 0.0:
				fire()
	move_and_slide()


func has_line_of_sight() -> bool:
	if player == null or player.dead or player.driving:
		return false
	var origin := global_position + Vector3.UP * SHOT_HEIGHT
	var endpoint := player.global_position + Vector3.UP * SHOT_HEIGHT
	var query := PhysicsRayQueryParameters3D.create(origin, endpoint)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.collider == player


func update_aim_line() -> void:
	var origin := global_position + Vector3.UP * SHOT_HEIGHT
	var direction := (locked_aim - origin).normalized()
	var endpoint := origin + direction * minf(origin.distance_to(locked_aim), 10.0)
	var query := PhysicsRayQueryParameters3D.create(origin, endpoint)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		endpoint = hit.position
	var distance := origin.distance_to(endpoint)
	aim_line.visible = distance > 0.1
	if aim_line.visible:
		aim_line.global_position = (origin + endpoint) * 0.5
		aim_line.look_at(endpoint, Vector3.UP)
		aim_line.scale.z = distance


func fire() -> void:
	var origin := global_position + Vector3.UP * SHOT_HEIGHT
	var direction := (locked_aim - origin).normalized()
	var endpoint := origin + direction * 25.0
	var query := PhysicsRayQueryParameters3D.create(origin, endpoint)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var hit_player := false
	if not hit.is_empty():
		endpoint = hit.position
		if hit.collider == player:
			player.take_damage(DAMAGE)
			hit_player = true
		elif hit.collider.has_method("take_damage"):
			hit.collider.take_damage(DAMAGE)
	magazine -= 1
	cooldown = SHOT_PAUSE
	flash_remaining = 0.07
	flash.visible = true
	cancel_aim()
	fired.emit(origin, endpoint, hit_player)


func cancel_aim() -> void:
	aiming = false
	aim_remaining = 0.0
	if aim_line != null:
		aim_line.visible = false


func take_damage(amount: int) -> void:
	if dead or amount <= 0:
		return
	health = maxi(0, health - amount)
	alerted = true
	hurt_remaining = 0.12
	if health == 0:
		dead = true
		velocity = Vector3.ZERO
		collision_layer = 0
		collision_mask = 0
		cancel_aim()
		flash.visible = false
		model.rotation.z = PI / 2
		defeated.emit()


func reset_enemy(at: Transform3D) -> void:
	global_transform = at
	health = MAX_HEALTH
	dead = false
	alerted = false
	has_last_seen = false
	last_seen = Vector3.ZERO
	navigation.clear()
	velocity = Vector3.ZERO
	cooldown = 0.0
	reload_remaining = 0.0
	magazine = MAGAZINE_SIZE
	flash_remaining = 0.0
	hurt_remaining = 0.0
	flash.visible = false
	model.rotation = Vector3.ZERO
	body_material.albedo_color = Color("795246")
	collision_layer = 1
	collision_mask = 1
	cancel_aim()


func state_text() -> String:
	if dead:
		return "побеждён"
	if reload_remaining > 0:
		return "перезаряжает"
	if aiming:
		return "целится — двигайся!"
	if navigation.planned and navigation.index < navigation.path.size():
		return "ищет у последней позиции"
	if alerted:
		return "насторожен"
	return "не заметил тебя"


func snapshot() -> Dictionary:
	return {"transform": global_transform, "health": health, "dead": dead,
		"alerted": alerted, "magazine": magazine, "cooldown": cooldown,
		"reload_remaining": reload_remaining, "last_seen": last_seen,
		"has_last_seen": has_last_seen}


func restore(data: Dictionary) -> void:
	reset_enemy(data.transform)
	health = data.health
	dead = data.dead
	alerted = data.alerted
	magazine = data.magazine
	cooldown = data.cooldown
	reload_remaining = data.reload_remaining
	last_seen = data.get("last_seen", Vector3.ZERO)
	has_last_seen = data.get("has_last_seen", false)
	if dead:
		collision_layer = 0
		collision_mask = 0
		model.rotation.z = PI / 2
