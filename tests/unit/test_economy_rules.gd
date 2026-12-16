extends "res://addons/gut/test.gd"
const Rules = preload("res://scripts/core/economy_rules.gd")
func context() -> Dictionary:
	return {"turn":1,"level":1,"cash":800,"opening_cash":800,"investments":0,"business_active":true,"supply_lost":false,"transport_cost":40,"crew_cost":50,"territory_income":0,"convoy_loss":0,"attack":{"target":"home","strength":2},"results":[]}
func test_existing_three_levels_have_expected_net_income() -> void:
	for pair in [[1,150],[2,270],[3,390]]:
		var data := context()
		data.level = pair[0]
		assert_eq(Rules.forecast(data).net,pair[1])
func test_calculation_is_pure_and_statement_attack_does_not_alias() -> void:
	var data := context()
	data.results.append({"id":"delivery","success":true})
	var original := data.duplicate(true)
	var statement := Rules.forecast(data)
	assert_eq_deep(data,original)
	statement.attack.strength = 99
	assert_eq(data.attack.strength,2)
func test_closed_business_keeps_existing_crew_cost() -> void:
	var data := context()
	data.business_active = false
	data.transport_cost = 0
	assert_eq(Rules.forecast(data).net,-50)
