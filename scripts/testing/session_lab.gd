extends Node

# Integration fixture for systems still intentionally hosted by the game session.
@export_enum("missions", "economy", "territories", "logistics", "police", "population") var system := "economy"

func _enter_tree() -> void:
	if system == "population":
		get_parent().population_profile = preload("res://scripts/ambient/port_population.gd").profile()


func _ready() -> void:
	if system != "population":
		call_deferred("configure")

func configure() -> void:
	var world := get_parent()
	match system:
		"missions":
			world.begin_turn()
			world.missions.start("delivery")
		"territories": world.open_map()
		"logistics": world.open_logistics()
		"police":
			world.begin_turn()
			world.start_chase()
