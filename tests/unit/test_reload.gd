extends "res://addons/gut/test.gd"
const Pistol = preload("res://scripts/pistol.gd")
class Actor extends CharacterBody3D:
	var dead := false
	var driving := false
var gun: Node3D
func before_each() -> void:
	var actor: Actor = add_child_autofree(Actor.new())
	gun = Pistol.new()
	actor.add_child(gun)
func test_reload_conserves_ammunition() -> void:
	gun.magazine = 3
	gun.reserve = 12
	assert_true(gun.try_reload())
	gun.tick(0.6)
	assert_eq(gun.magazine,3)
	gun.tick(0.7)
	assert_eq(gun.magazine,8)
	assert_eq(gun.reserve,7)
func test_cancel_does_not_transfer_or_lose_ammo() -> void:
	gun.magazine = 2
	assert_true(gun.try_reload())
	gun.tick(0.5)
	gun.cancel_reload()
	gun.tick(2.0)
	assert_eq(gun.magazine,2)
	assert_eq(gun.reserve,24)
func test_last_partial_reload_and_reset() -> void:
	gun.magazine = 0
	gun.reserve = 3
	gun.try_reload()
	gun.tick(1.3)
	assert_eq(gun.magazine,3)
	assert_eq(gun.reserve,0)
	gun.reset_ammo()
	assert_eq(gun.magazine,8)
	assert_eq(gun.reserve,24)
