extends "res://addons/gut/test.gd"
const Placement = preload("res://scripts/toolkit/placement.gd")
const Library = preload("res://scripts/toolkit/asset_library.gd")
const Roads = preload("res://scripts/toolkit/road_builder.gd")
func test_seeded_scatter_respects_overlap_and_protected_routes() -> void:
	var lib := Library.new()
	lib.scan()
	var zones := {"yard":{"kind":"courtyard","rect":[10,10,25,25]}}
	var rules := [{"id":"litter","zone":"yard","assets":["trash_cluster","bench"],"count":12}]
	var protected := [{"id":"mission","rect":[10,10,5,25]}]
	var a := Placement.scatter(rules,zones,lib.entries,{"segments":[]},[],protected,42)
	var b := Placement.scatter(rules,zones,lib.entries,{"segments":[]},[],protected,42)
	assert_eq_deep(a,b)
	assert_eq(a.errors.size(),0)
	assert_eq(a.placements.size(),12)
	var occupied: Array = []
	for item in a.placements:
		assert_eq(Placement.allowed(item,lib.entries[item.asset],zones.yard,{"segments":[]},occupied,protected),"")
		occupied.append(Placement.footprint(item,lib.entries[item.asset]))
func test_rejects_road_floating_and_incompatible_zones() -> void:
	var lib := Library.new()
	lib.scan()
	var item := {"id":"x","asset":"bench","at":[0,0,0]}
	var zone := {"kind":"courtyard","rect":[-10,-10,20,20]}
	var road := Roads.plan([{"id":"street","points":[[0,-20],[0,20]]}])
	assert_eq(Placement.allowed(item,lib.entries.bench,zone,road,[],[]),"Blocked carriageway")
	item.at[1] = 2
	assert_eq(Placement.allowed(item,lib.entries.bench,zone,{"segments":[]},[],[]),"Object floating or below surface")
	assert_gt(Placement.scatter([{"id":"bad","zone":"yard","assets":["hvac"],"count":1}],{"yard":zone},lib.entries,road,[],[],3).errors.size(),0)
