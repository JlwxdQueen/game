extends Node

# Integration fixture for systems still intentionally hosted by the game session.
@export_enum("missions", "economy", "territories", "logistics", "police") var system := "economy"
func _ready() -> void:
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
