extends RefCounted

# Pure existing turn calculation. No Nodes, UI, physics, or session mutation.
static func forecast(data: Dictionary) -> Dictionary:
	var revenue: int = 300 + (data.level - 1) * 160
	if not data.business_active or data.supply_lost:
		revenue = 0
	var business_cost: int = 60 + (data.level - 1) * 40 if data.business_active else 0
	var transport_cost: int = data.transport_cost
	var crew_cost: int = data.crew_cost
	var territory_income: int = data.territory_income
	var bonus := 0
	var losses: int = data.convoy_loss
	for result in data.results:
		if result.id == "delivery":
			if result.success:
				bonus += 120
			else:
				losses += 80
		elif result.id == "capture":
			if result.success:
				bonus += 180
			else:
				losses += 60
	var income: int = revenue + territory_income + bonus
	var expenses: int = business_cost + transport_cost + crew_cost + losses
	return {"turn": data.turn, "level": data.level, "opening_cash": data.opening_cash,
		"investments": data.investments, "revenue": revenue,
		"business_cost": business_cost, "crew_cost": crew_cost,
		"transport_cost": transport_cost,
		"territory_income": territory_income,
		"mission_bonus": bonus, "mission_losses": losses,
		"business_active": data.business_active, "supply_lost": data.supply_lost,
		"attack": data.attack.duplicate(true),
		"income": income, "expenses": expenses, "net": income - expenses,
		"closing_cash": data.cash + income - expenses}

