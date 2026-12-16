extends "res://addons/gut/test.gd"
const Economy = preload("res://scripts/economy.gd")
class Supply extends RefCounted:
	var business_active := true
	var supply_lost := false
	var convoy_loss := 0
	var event := {"target":"home","strength":2}
	func transport_cost() -> int: return 40 if business_active else 0
	func crew_cost() -> int: return 50
class Territory extends RefCounted:
	var income := 0
	func racket_income() -> int: return income
class Operations extends RefCounted:
	var results: Array[Dictionary] = []
class Context extends Node3D:
	var logistics := Supply.new()
	var territories := Territory.new()
	var missions := Operations.new()
var host: Context
var economy: Node
func before_each() -> void:
	host = autofree(Context.new())
	economy = autofree(Economy.new())
	economy.world = host
func test_initial_forecast_preserves_existing_balance() -> void:
	var value: Dictionary = economy.forecast()
	assert_eq(value.revenue,300)
	assert_eq(value.net,150)
	assert_eq(value.closing_cash,950)
func test_operations_and_territory_income_are_separate() -> void:
	host.territories.income = 60
	host.missions.results.assign([{"id":"delivery","success":true},{"id":"capture","success":true}])
	var value: Dictionary = economy.forecast()
	assert_eq(value.mission_bonus,300)
	assert_eq(value.net,510)
func test_lost_supply_zeroes_revenue_but_keeps_expenses() -> void:
	host.logistics.supply_lost = true
	host.logistics.convoy_loss = 100
	host.missions.results.assign([{"id":"delivery","success":false}])
	var value: Dictionary = economy.forecast()
	assert_eq(value.revenue,0)
	assert_eq(value.mission_losses,180)
	assert_eq(value.net,-330)
func test_upgrade_charges_once_and_obeys_budget_and_phase() -> void:
	assert_true(economy.upgrade())
	assert_eq(economy.cash,400)
	assert_eq(economy.business_level,2)
	assert_false(economy.upgrade())
	economy.phase = Economy.Phase.OPERATIONS
	assert_false(economy.upgrade())
func test_snapshot_and_cached_statement_do_not_alias_live_state() -> void:
	economy.ledger.append({"missions":[{"id":"delivery","success":true}]})
	var saved: Dictionary = economy.snapshot()
	saved.ledger[0].missions[0].success = false
	assert_true(economy.ledger[0].missions[0].success)
	economy.last_statement = {"closing_cash":123,"nested":{"value":1}}
	economy.phase = Economy.Phase.RESULTS
	var value: Dictionary = economy.forecast()
	value.nested.value = 2
	assert_eq(economy.last_statement.nested.value,1)
