extends SceneTree

const Layout = preload("res://scripts/district_layout.gd")
const Driver = preload("res://tests/drive_helpers.gd")
var world: Node3D
var failures := 0


func _initialize() -> void:
	call_deferred("run_checks")


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func check(condition: bool, message: String) -> void:
	print(("PASS: " if condition else "FAIL: ") + message)
	if not condition:
		failures += 1


func action(name: String) -> void:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = true
	world._unhandled_input(event)


func walk_north_to(z: float) -> void:
	Input.action_press("move_forward")
	Input.action_press("sprint")
	for i in 600:
		await physics_frame
		if world.player.position.z <= z or world.player.dead:
			break
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await frames(8)


func win_fight() -> void:
	for i in 4:
		var facing: Vector3 = world.enemy.position
		facing.y = world.player.position.y
		world.player.look_at(facing)
		world.player.pistol.try_fire()
		await frames(16)


func clear_parked_car() -> void:
	# The east-facing car is parked across the approach. Walk around its nose,
	# rather than asking the controller to walk straight through the vehicle.
	Input.action_press("move_right")
	for i in 180:
		await physics_frame
		if world.player.position.x > world.car.position.x + 3.0:
			break
	Input.action_release("move_right")
	await frames(20)


func run_checks() -> void:
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	world.player.camera = null
	check(get_nodes_in_group("map_building").size() >= 19 and Layout.ROADS.size() >= 9, "district has residential blocks, warehouse yards and container port")
	for point in [Layout.HOME, Layout.YARDS, Layout.DOCKS, Layout.SUPPLIER, Layout.ROUTE_DEFENSE]:
		var path: PackedVector2Array = world.police.grid.get_point_path(world.police.nearest_cell(Layout.CAR_SPAWN), world.police.nearest_cell(point))
		check(not path.is_empty(), "street network reaches gameplay point " + str(point))
	for route in [Layout.SAFE_ROUTE, Layout.SHORT_ROUTE]:
		var valid := true
		for i in range(route.size() - 1):
			var from: Vector3 = route[i]
			var to: Vector3 = route[i + 1]
			for sample in 101:
				var at := from.lerp(to, sample / 100.0)
				var on_road := false
				for road: Rect2 in Layout.ROADS:
					if road.has_point(Vector2(at.x, at.z)):
						on_road = true
				valid = valid and on_road
		check(valid, "supply route follows actual streets")
	world.begin_turn()
	await frames(5)
	var arrow: Vector2 = world.minimap.project_world(world.player.position)
	check(world.minimap.AREA.has_point(arrow), "local minimap includes player")
	action("minimap_overview")
	check(world.minimap.overview and world.minimap.AREA.has_point(world.minimap.project_world(Layout.SUPPLIER)), "V shows whole district and remote port")
	action("delivery_mission")
	check(world.missions.objective_position() == Layout.SUPPLIER, "delivery goal and map use port supplier")
	action("interact")
	check(world.car.occupied, "home spawn allows immediate entry into parked car")
	var outbound: bool = await Driver.drive(world, [Vector3(-48, 0, -66), Layout.SUPPLIER])
	check(outbound, "drive from home through two intersections to port")
	if not outbound:
		quit(1)
		return
	action("interact")
	check(world.missions.stage == "deliver", "load cargo at actual port gate")
	check(await Driver.drive(world, [Vector3(64, 0, 40), Layout.DELIVERY_DROP]), "drive loaded car back through warehouse avenue")
	action("interact")
	check(world.missions.states.delivery == world.missions.State.SUCCESS, "unload at residential home point")
	world.start_capture("yards")
	check(await Driver.drive(world, [Vector3(40, 0, 40)]), "drive from home to warehouse approach")
	action("interact")
	check(not world.car.occupied, "exit car for warehouse battle")
	await clear_parked_car()
	await walk_north_to(Layout.YARDS.z + 9)
	await win_fight()
	check(world.enemy.dead and not world.player.dead, "win warehouse battle after approaching on foot")
	if not world.enemy.dead or world.player.dead:
		print("Battle positions: ", world.player.position, " / ", world.enemy.position, " health=", world.enemy.health)
		quit(1)
		return
	await walk_north_to(Layout.YARDS.z + 1.5)
	action("interact")
	check(world.territories.owners.yards == world.territories.PLAYER, "occupy quarter on same district scene")
	world.end_turn()
	check(world.economy.last_statement.mission_bonus == 300 and world.economy.last_statement.territory_income == 60, "district operations feed turn settlement")
	world.next_turn()
	world.upgrade_business()
	world.begin_turn()
	world.missions.start("delivery")
	world.missions.abandon()
	world.end_turn()
	world.next_turn()
	world.begin_turn()
	check(world.logistics.is_pending(), "third turn threatens acquired warehouse quarter")
	world.start_defense()
	action("interact")
	check(world.car.occupied, "new-turn home car remains usable for defense")
	check(await Driver.drive(world, [Vector3(-48, 0, 40), Vector3(40, 0, 40), Vector3(40, 0, 27)]), "drive across district to threatened warehouse")
	action("interact")
	await walk_north_to(Layout.YARDS.z + 6)
	await win_fight()
	check(world.enemy.dead and not world.player.dead, "defend warehouse on foot after district drive")
	await walk_north_to(Layout.YARDS.z + 1.5)
	action("interact")
	check(world.logistics.event.status == "saved", "confirm defense in real warehouse yard")
	world.end_turn()
	check(world.economy.ledger.size() == 3 and world.territories.owners.yards == world.territories.PLAYER, "three-turn integrated district loop retains business, territory and history")
	print("CHECKS COMPLETE; failures=", failures)
	world.queue_free()
	await process_frame
	quit(failures)
