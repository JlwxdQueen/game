extends "res://scripts/world.gd"
## Same session as the game; only start in operations with the existing ambient profile.

func _ready() -> void:
	population_profile = PortPopulation.profile()
	super._ready()
	if not begin_turn():
		push_error("District Playground could not start operations")
		get_tree().quit(1)
