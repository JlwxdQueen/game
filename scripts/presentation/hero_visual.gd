extends RefCounted

const HERO := preload("res://scenes/characters/harbor.tscn")


static func install(player: CharacterBody3D) -> void:
	var hero := HERO.instantiate()
	var mesh := hero.get_node("Adult/Skeleton3D/Harbor") as MeshInstance3D
	if not player.replace_visual(hero, mesh, 0):
		hero.free()
		push_error("CharacterView rejected the hero visual")
