extends Node3D

@export_enum("Pistol range", "Combat", "Driving") var mode := 0
var player: CharacterBody3D
var car: CharacterBody3D
var enemy: CharacterBody3D
var target: StaticBody3D
var camera: Camera3D
var status: Label
func _ready() -> void:
	preload("res://scripts/core/input_bindings.gd").configure()
	preload("res://scripts/presentation/city_environment.gd").build(self)
	var factory = preload("res://scripts/presentation/primitive_factory.gd")
	# Keep a straight approach long enough to reach top speed in Driving Lab.
	var ground_size := Vector3(300,0.6,300) if mode == 2 else Vector3(100,0.6,100)
	var wall_at := Vector3(-14,1.5,-10) if mode == 2 else Vector3(0,1.5,-10)
	factory.block(self,"Ground",ground_size,Vector3(0,-0.3,0),Color("777c79"))
	factory.block(self,"Wall",Vector3(8,3,1),wall_at,Color("777c79"))
	camera = Camera3D.new()
	camera.fov = 49
	add_child(camera)
	camera.current = true
	if mode == 2:
		factory.block(self,"LowCurb",Vector3(10,0.18,10),Vector3(12,0.09,-2),Color("888176"))
		car = preload("res://scripts/car.gd").new()
		add_child(car)
		car.position = Vector3(0,0.1,3)
		car.occupied = true
	else:
		player = preload("res://scripts/player.gd").new()
		add_child(player)
		player.position = Vector3(0,0.1,3)
		player.camera = camera
		target = preload("res://scripts/target.gd").new()
		add_child(target)
		target.position = Vector3(4,0,-1)
		if mode == 1:
			enemy = preload("res://scripts/enemy.gd").new()
			add_child(enemy)
			enemy.position = Vector3(5,0.1,-6)
			enemy.player = player
	var canvas := CanvasLayer.new()
	add_child(canvas)
	status = Label.new()
	status.position = Vector2(22,18)
	canvas.add_child(status)
func _process(_delta: float) -> void:
	var actor: Node3D = car if mode == 2 else player
	camera.position = actor.position + Vector3(0,26,18)
	camera.look_at(actor.position)
	if mode == 2:
		var drive_status := "ручник" if Input.is_action_pressed("handbrake") else "газ/накат"
		status.text = "ЛАБОРАТОРИЯ ВОЖДЕНИЯ · WASD · Пробел — ручник · Backspace — сброс\nСкорость: %d км/ч · %s · прямо — разгон · слева — стена · справа — площадка 18 см" % [car.speed_kmh(), drive_status]
	else:
		status.text = "ЛАБОРАТОРИЯ БОЯ · WASD · мышь / ЛКМ · R · Backspace — сброс\nЗдоровье: %s · Патроны: %s + %s" % [player.health,player.pistol.magazine,player.pistol.reserve]
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("reset"):
		if mode == 2:
			car.position = Vector3(0,0.1,3)
			car.rotation = Vector3.ZERO
			car.reset_motion()
		else:
			player.position = Vector3(0,0.1,3)
			player.restore_health(100)
			player.pistol.reset_ammo()
			target.reset_target()
			if enemy != null:
				enemy.reset_enemy(Transform3D(Basis.IDENTITY,Vector3(5,0.1,-6)))
	elif mode != 2 and event.is_action_pressed("fire"):
		player.pistol.request_fire()
	elif mode != 2 and event.is_action_pressed("reload"):
		player.pistol.try_reload()
