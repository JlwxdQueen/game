extends "res://addons/gut/test.gd"
const Territories = preload("res://scripts/territories.gd")
var territory: Node
func before_each() -> void:
	territory = autofree(Territories.new())
func test_capture_requires_owned_neighbor() -> void:
	assert_true(territory.can_capture("yards"))
	assert_false(territory.can_capture("docks"))
	assert_false(territory.can_capture("missing"))
	assert_true(territory.claim("yards"))
	assert_true(territory.can_capture("docks"))
func test_income_and_loss_preserve_home() -> void:
	territory.claim("yards")
	territory.claim("docks")
	assert_eq(territory.racket_income(),160)
	assert_false(territory.lose("home"))
	assert_true(territory.lose("yards"))
	assert_eq(territory.racket_income(),100)
func test_snapshot_is_deep_and_restore_retains_owners() -> void:
	var saved: Dictionary = territory.snapshot()
	territory.claim("yards")
	assert_eq(saved.owners.yards,Territories.RIVALS)
	territory.restore(saved)
	assert_eq(territory.owners.yards,Territories.RIVALS)
	territory.owners.docks = Territories.PLAYER
	assert_eq(saved.owners.docks,Territories.RIVALS)
