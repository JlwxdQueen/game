extends Node

enum Phase { PLANNING, OPERATIONS, RESULTS }

const STARTING_CASH := 800
const MAX_LEVEL := 3

var world: Node3D
var phase := Phase.PLANNING
var turn := 1
var cash := STARTING_CASH
var business_level := 1
var opening_cash := STARTING_CASH
var investment_this_turn := 0
var ledger: Array[Dictionary] = []
var last_statement: Dictionary = {}
var message := ""


func _ready() -> void:
	world = get_parent()


func upgrade_cost() -> int:
	return 400 * business_level


func upgrade() -> bool:
	if phase != Phase.PLANNING:
		message = "Улучшать бизнес можно только в начале хода."
		return false
	if not world.logistics.business_active:
		message = "Сначала восстанови разорённую точку в поставках: L."
		return false
	if business_level >= MAX_LEVEL:
		message = "Точка уже улучшена до максимума."
		return false
	if cash < upgrade_cost():
		message = "На улучшение не хватает денег."
		return false
	var cost := upgrade_cost()
	cash -= cost
	investment_this_turn += cost
	business_level += 1
	message = "Улучшение оплачено. Прогноз пересчитан."
	return true


func begin_operations() -> bool:
	if phase != Phase.PLANNING:
		return false
	phase = Phase.OPERATIONS
	message = ""
	return true


func forecast() -> Dictionary:
	if phase == Phase.RESULTS and not last_statement.is_empty():
		return last_statement.duplicate(true)
	return preload("res://scripts/core/economy_rules.gd").forecast({
		"turn": turn, "level": business_level, "cash": cash,
		"opening_cash": opening_cash, "investments": investment_this_turn,
		"business_active": world.logistics.business_active,
		"supply_lost": world.logistics.supply_lost,
		"transport_cost": world.logistics.transport_cost(),
		"crew_cost": world.logistics.crew_cost(),
		"territory_income": world.territories.racket_income(),
		"convoy_loss": world.logistics.convoy_loss,
		"attack": world.logistics.event,
		"results": world.missions.results,
	})


func end_blocker() -> String:
	if phase != Phase.OPERATIONS:
		return "Сначала начни выезды."
	if world.police.active() or world.arrested:
		return "Сначала уйди от полиции."
	if not world.missions.active_id.is_empty():
		return "Заверши активную операцию или откажись от неё: X."
	if world.logistics.is_pending():
		return "Сильное нападение ещё не решено: 3 — защита."
	if world.missions.results.is_empty():
		return "Нужен хотя бы один результат операции: успех или провал."
	return ""


func settle() -> bool:
	if phase == Phase.RESULTS:
		message = "Этот ход уже рассчитан."
		return false
	var blocker := end_blocker()
	if not blocker.is_empty():
		message = blocker
		return false
	# Phase changes before any credit: repeated clicks cannot settle this turn twice.
	var statement := forecast()
	phase = Phase.RESULTS
	cash = statement.closing_cash
	statement["missions"] = world.missions.results.duplicate(true)
	last_statement = statement.duplicate(true)
	ledger.append(statement.duplicate(true))
	message = "Ход рассчитан. Деньги уже начислены."
	return true


func next_turn() -> bool:
	if phase != Phase.RESULTS:
		return false
	turn += 1
	phase = Phase.PLANNING
	opening_cash = cash
	investment_this_turn = 0
	message = ""
	return true


func snapshot() -> Dictionary:
	return {"phase": phase, "turn": turn, "cash": cash, "business_level": business_level,
		"opening_cash": opening_cash, "investment_this_turn": investment_this_turn,
		"ledger": ledger.duplicate(true), "last_statement": last_statement.duplicate(true)}


func restore(data: Dictionary) -> void:
	phase = data.phase
	turn = data.turn
	cash = data.cash
	business_level = data.business_level
	opening_cash = data.opening_cash
	investment_this_turn = data.investment_this_turn
	ledger.assign(data.ledger.duplicate(true))
	last_statement = data.last_statement.duplicate(true)
	message = ""
