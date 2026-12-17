extends "res://addons/gut/test.gd"

const Port = preload("res://scripts/maps/port_map.gd")
# Independent transcription of the SVG line endpoints.
const PAIRS := [
	"01-02", "01-03", "01-04", "02-05", "02-09", "03-04", "03-05", "03-07", "03-16",
	"04-13", "05-06", "05-07", "05-09", "06-08", "06-10", "07-08", "07-16", "08-11",
	"08-12", "09-10", "10-11", "11-12", "12-15", "13-14", "14-15", "14-16", "15-16",
]

var data: Dictionary


func before_each() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string(Port.PATH))


func test_all_svg_pairs_are_bidirectional_and_sorted() -> void:
	var result := Port.load_map()
	assert_eq(result.errors, [])
	var plan = result.map
	assert_eq(plan.territories.size(), 16)
	var pairs := []
	var undecided := []
	for id in plan.territories:
		if plan.territories[id].initial_owner == "":
			undecided.append(id)
		for other in plan.neighbors(id):
			assert_has(plan.neighbors(other), id)
			if id < other:
				pairs.append(id + "-" + other)
	pairs.sort()
	undecided.sort()
	assert_eq(pairs, PAIRS)
	assert_eq(undecided, ["05", "09", "13"])


func test_home_choices_and_two_terminal_routes() -> void:
	data.edges.reverse()
	var plan = Port.build(data).map
	plan.neighbors("01").clear()
	assert_eq(plan.neighbors("01"), ["02", "03", "04"])
	assert_eq(plan.neighbors("99"), [])
	for route in [["01", "04", "13", "14"], ["01", "03", "16", "14"]]:
		for i in range(1, route.size()):
			assert_has(plan.neighbors(route[i - 1]), route[i])


func test_depot_is_the_only_link_from_factories_within_north_line() -> void:
	var plan = Port.load_map().map
	var north := ["09", "10", "11", "12"]
	assert_eq(plan.neighbors("09").filter(func(id): return id in north), ["10"])
	assert_has(plan.neighbors("10"), "11")
	assert_has(plan.neighbors("11"), "12")


func _reject(field: String, id: String) -> void:
	var result := Port.build(data)
	assert_null(result.map)
	assert_string_contains(str(result.errors), field)
	assert_string_contains(str(result.errors), id)


func test_reversed_duplicate() -> void:
	data.edges.append(["04", "01"])
	_reject("edges", "04")


func test_loop_and_unknown_endpoint() -> void:
	data.edges.append(["12", "12"])
	_reject("edges", "12")
	data.edges[-1] = ["12", "99"]
	_reject("edges", "99")


func test_missing_and_duplicate_territory() -> void:
	var removed = data.territories.pop_back()
	_reject("territories", removed.id)
	data.territories.append(data.territories[0])
	_reject("territories", data.territories[0].id)


func test_disconnected_graph_even_with_27_pairs() -> void:
	data.edges.erase(["04", "13"])
	data.edges.erase(["13", "14"])
	data.edges.append(["01", "05"])
	data.edges.append(["02", "03"])
	_reject("edges", "13")


func test_required_metadata() -> void:
	data.territories[0].initial_owner = ""
	_reject("initial_owner", "01")
	data.territories[0].initial_owner = "player"
	data.territories[0].title = " "
	_reject("title", "01")
