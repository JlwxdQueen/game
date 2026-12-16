extends Resource

@export var id: String
@export var title: String
@export_range(1, 6) var floors := 3
@export var height := 8.4
@export var brick_kind := "brick"
@export var brick_tint := Color("966f59")
@export var window_width := 1.5
@export var window_spacing := 3.8
@export var cornice := 0
@export var roof_layout := 0
@export var escape_offset := 0.0
