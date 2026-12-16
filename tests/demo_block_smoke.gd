extends SceneTree
const Layout = preload("res://scripts/district_layout.gd")
var failures := 0
func _initialize() -> void:
	call_deferred("run")
func check(value: bool, message: String) -> void:
	print("PASS: " if value else "FAIL: ", message)
	if not value:
		failures += 1
func run() -> void:
	var world := load("res://scenes/main.tscn").instantiate() as Node3D
	root.add_child(world)
	world.begin_turn()
	for i in 4:
		await physics_frame
	var profiles: Dictionary = {}
	var expected_escapes := 0
	var footprint_clear := true
	for building in get_nodes_in_group("map_building"):
		if not building.has_meta("building_profile"):
			continue
		var profile: Resource = building.get_meta("building_profile")
		profiles[profile.id] = true
		if profile.floors > 1:
			expected_escapes += 1
			var found := false
			for child in building.get_children():
				found = found or child.is_in_group("fire_escape")
			check(found, "residential parcel has its own complete escape: " + profile.id)
		var footprint: Rect2 = building.get_meta("map_rect")
		for road: Rect2 in Layout.ROADS:
			footprint_clear = footprint_clear and not footprint.intersects(road)
	check(profiles.size() == 7, "seven reusable building variants are actually placed")
	check(expected_escapes == 7 and get_nodes_in_group("fire_escape").size() == 7, "all apartment parcels receive escape modules regardless of node names")
	check(footprint_clear, "all building bodies remain outside existing road corridors")
	var vehicles := get_nodes_in_group("parked_vehicle")
	var models: Dictionary = {}
	var route_clear := true
	for vehicle in vehicles:
		models[vehicle.get_meta("vehicle_model")] = true
		route_clear = route_clear and absf(vehicle.position.x + 48.0) > 3.0
	check(vehicles.size() == 5 and models.size() == 4, "five parked cars use four different models")
	check(route_clear, "parked vehicles leave the driving corridor clear")
	print("DEMO BLOCK CHECKS COMPLETE; failures=", failures)
	world.queue_free()
	await process_frame
	quit(failures)
