extends Control

const Layout = preload("res://scripts/district_layout.gd")
const AREA := Rect2(10, 30, 240, 200)
var world: Node3D
var overview := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(260, 260)
	size = custom_minimum_size


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		toggle_overview()
		accept_event()


func toggle_overview() -> void:
	overview = not overview
	queue_redraw()


func actor() -> Node3D:
	return world.car if world.car.occupied else world.player


func view_rect() -> Rect2:
	if overview:
		return Layout.BOUNDS
	var center := Vector2(actor().global_position.x, actor().global_position.z)
	return Rect2(center - Vector2(72, 60), Vector2(144, 120))


func project_world(point: Vector3) -> Vector2:
	return project_flat(Vector2(point.x, point.z))


func project_flat(point: Vector2) -> Vector2:
	var view := view_rect()
	return AREA.position + (point - view.position) / view.size * AREA.size


func draw_world_rect(rect: Rect2, color: Color) -> void:
	var clipped := rect.intersection(view_rect())
	if clipped.has_area():
		draw_rect(Rect2(project_flat(clipped.position), clipped.size / view_rect().size * AREA.size), color)


func clipped_line(a: Vector2, b: Vector2) -> PackedVector2Array:
	var direction := b - a
	var p := [-direction.x, direction.x, -direction.y, direction.y]
	var q := [a.x - AREA.position.x, AREA.end.x - a.x, a.y - AREA.position.y, AREA.end.y - a.y]
	var start := 0.0
	var finish := 1.0
	for i in 4:
		if absf(p[i]) < 0.00001:
			if q[i] < 0:
				return PackedVector2Array()
		else:
			var ratio: float = q[i] / p[i]
			if p[i] < 0:
				start = maxf(start, ratio)
			else:
				finish = minf(finish, ratio)
			if start > finish:
				return PackedVector2Array()
	return PackedVector2Array([a + direction * start, a + direction * finish])


func icon(point: Vector3, color: Color, radius: float, square: bool = false) -> void:
	var at := project_world(point)
	if not AREA.grow(-radius - 1).has_point(at):
		return
	if square:
		draw_rect(Rect2(at - Vector2.ONE * (radius + 1), Vector2.ONE * (radius + 1) * 2), Color("0d151c"))
		draw_rect(Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2), color)
	else:
		draw_circle(at, radius + 1.3, Color("0d151c"))
		draw_circle(at, radius, color)


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if world == null or world.player == null:
		return
	draw_style_box(panel_style(), Rect2(Vector2.ZERO, size))
	draw_rect(AREA, Color("233945"))
	draw_world_rect(Layout.BOUNDS, Color("303c3d"))
	draw_world_rect(Layout.WATER, Color("3b6878"))
	for id: String in Layout.DISTRICT_RECTS:
		var own: bool = world.territories.owners[id] == world.territories.PLAYER
		draw_world_rect(Layout.DISTRICT_RECTS[id], Color("375046") if own else Color("503e40"))
	for road: Rect2 in Layout.ROADS:
		draw_world_rect(road, Color("829297"))
	for building in get_tree().get_nodes_in_group("map_building"):
		draw_world_rect(building.get_meta("map_rect"), building.get_meta("map_color"))
	var points: Array = world.logistics.ROUTES[world.logistics.route_id].points
	for i in range(points.size() - 1):
		var segment := clipped_line(project_world(points[i]), project_world(points[i + 1]))
		if segment.size() == 2:
			draw_line(segment[0], segment[1], Color("68c8d6") if not world.logistics.supply_lost else Color("b95c51"), 1.8, true)
	icon(Layout.HOME, Color("a0da9a"), 4, true)
	icon(Layout.SUPPLIER, Color("71d4e6"), 4, true)
	if not world.car.occupied:
		icon(world.car.global_position, Color("5197fa"), 4, true)
	if not world.enemy.dead and actor().global_position.distance_to(world.enemy.global_position) < 28:
		icon(world.enemy.global_position, Color("f3786d"), 3)
	if world.police.active() and actor().global_position.distance_to(world.police.global_position) < 65:
		icon(world.police.global_position, Color("8cc9ff"), 5, true)
		icon(world.police.global_position + Vector3(2, 0, 0), Color("f37276"), 2)
	if not world.missions.active_id.is_empty():
		var goal: Vector3 = world.missions.objective_position()
		var projected := project_world(goal)
		var inset := AREA.grow(-9)
		var at := Vector2(clampf(projected.x, inset.position.x, inset.end.x), clampf(projected.y, inset.position.y, inset.end.y))
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -6), at + Vector2(6, 0), at + Vector2(0, 6), at + Vector2(-6, 0)]), Color("ffcc6d"))
		if not AREA.has_point(projected):
			var direction := (projected - at).normalized()
			draw_line(at - direction * 7, at + direction * 5, Color("ffffff"), 2, true)
	var player_at := project_world(actor().global_position)
	var forward := Vector2(-actor().global_transform.basis.z.x, -actor().global_transform.basis.z.z).normalized()
	var right := Vector2(-forward.y, forward.x)
	var triangle := PackedVector2Array([player_at + forward * 8, player_at - forward * 5 + right * 5, player_at - forward * 5 - right * 5])
	draw_colored_polygon(triangle, Color("ffe36a"))
	draw_polyline(PackedVector2Array([triangle[0], triangle[1], triangle[2], triangle[0]]), Color("15202a"), 1.5, true)
	draw_rect(AREA, Color("738994"), false, 1)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(12, 21), "РАЙОН" if overview else world.territories.title_of(Layout.district_at(actor().global_position)).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, 215, 13, Color("e6eeee"))
	draw_string(font, Vector2(230, 21), "N↑", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("d0e7eb"))
	draw_string(font, Vector2(12, 250), "V / клик — локально" if overview else "V / клик — весь район", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("c4d2d7"))


func panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.06, 0.08, 0.95)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	return style
