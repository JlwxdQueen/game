extends RefCounted

# Shared coordinates keep missions, territory ownership, roads and both maps aligned.
const BOUNDS := Rect2(-120, -100, 240, 200)
const DRIVABLE_BOUNDS := Rect2(-115, -93, 230, 186)
const WATER := Rect2(-145, -125, 290, 30)
const PLAYER_SPAWN := Vector3(-44.8, 0.1, 60)
const CAR_SPAWN := Vector3(-48, 0.1, 60)
const TARGET := Vector3(-30, 0, 64)
const HOME := Vector3(-48, 0, 40)
const YARDS := Vector3(40, 0, 14)
const DOCKS := Vector3(48, 0, -82)
const SUPPLIER := Vector3(64, 0, -66)
const DELIVERY_DROP := Vector3(-48, 0, 40)
const ROUTE_DEFENSE := Vector3(64, 0, 8)
const ROAD_WIDTH := 14.0
const ROADS := [
	Rect2(-103, -73, 14, 158), Rect2(-55, -73, 14, 158),
	Rect2(-7, -93, 14, 186), Rect2(57, -93, 14, 178), Rect2(93, -73, 14, 158),
	Rect2(-112, -73, 224, 14), Rect2(-112, -23, 224, 14),
	Rect2(-112, 33, 224, 14), Rect2(-112, 71, 224, 14),
]
const DISTRICT_RECTS := {
	"home": Rect2(-112, -5, 104, 95),
	"yards": Rect2(8, -5, 104, 95),
	"docks": Rect2(8, -92, 104, 68),
}
const SAFE_ROUTE := [SUPPLIER, Vector3(-96, 0, -66), Vector3(-96, 0, 78), Vector3(-48, 0, 78), HOME]
const SHORT_ROUTE := [SUPPLIER, Vector3(64, 0, 40), HOME]


static func district_at(point: Vector3) -> String:
	if point.z < -23:
		return "docks"
	var flat := Vector2(point.x, point.z)
	for id: String in DISTRICT_RECTS:
		if DISTRICT_RECTS[id].has_point(flat):
			return id
	var best := "home"
	var distance := INF
	for id: String in DISTRICT_RECTS:
		var d := flat.distance_squared_to(DISTRICT_RECTS[id].get_center())
		if d < distance:
			distance = d
			best = id
	return best
