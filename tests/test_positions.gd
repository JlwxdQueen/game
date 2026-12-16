extends RefCounted

# Real, unobstructed fixtures in the current district (southern road and west block).
const Layout = preload("res://scripts/district_layout.gd")
const CLEAR_PLAYER := Vector3(-64, 0.1, 78)
const CLEAR_ENEMY := Vector3(-59, 0.1, 78)
const FAR_ENEMY := Vector3(-54, 0.1, 78)
const WALL_FRONT := Vector3(-72, 0.1, -6)
const WALL_NEAR := Vector3(-72, 0.1, -2.55)
const WALL_BACK := Vector3(-72, 0.1, 34)
const WALL_FACE_Z := -2.0
const WALL_LAST_SEEN := Vector3(-96, 0, -16)
