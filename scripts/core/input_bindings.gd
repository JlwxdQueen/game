extends RefCounted

static func configure() -> void:
	var actions := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"sprint": [KEY_SHIFT], "handbrake": [KEY_SPACE],
		"interact": [KEY_E], "reload": [KEY_R], "reset": [KEY_BACKSPACE], "pause_game": [KEY_ESCAPE],
		"retry": [KEY_ENTER, KEY_KP_ENTER],
		"delivery_mission": [KEY_1], "capture_mission": [KEY_2], "abandon_mission": [KEY_X],
		"management": [KEY_B], "upgrade_business": [KEY_U], "end_turn": [KEY_N],
		"territory_map": [KEY_M], "map_docks": [KEY_3], "logistics": [KEY_L],
		"police_test": [KEY_P], "minimap_overview": [KEY_V]
	}
	for action: String in actions:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key: int in actions[action]:
			var exists := false
			for event in InputMap.action_get_events(action):
				exists = exists or (event is InputEventKey and event.physical_keycode == key)
			if not exists:
				var event := InputEventKey.new()
				event.physical_keycode = key
				InputMap.action_add_event(action, event)
	if not InputMap.has_action("fire"):
		InputMap.add_action("fire")
	# Preserve meaningful custom mappings; repair only an absent/empty fire action.
	if InputMap.action_get_events("fire").is_empty():
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("fire", mouse)

	# Retire the walking-camera actions, never the keys of other actions.
	for obsolete in ["camera_recenter", "camera_turn_left", "camera_turn_right"]:
		if InputMap.has_action(obsolete):
			InputMap.erase_action(obsolete)
	# Driving camera: preserve custom mapping (including a deliberate empty
	# mapping) and do not claim a key already assigned to another action.
	var camera_keys := {"camera_mode": KEY_C, "camera_settings": KEY_K, "camera_lead": KEY_H, "camera_less_lead": KEY_MINUS, "camera_more_lead": KEY_EQUAL}
	for action in camera_keys:
		if InputMap.has_action(action):
			continue
		var key: int = camera_keys[action]
		var used := false
		for other in InputMap.get_actions():
			# Built-in file dialog shortcuts are inactive in these scenes.
			if other.begins_with("ui_filedialog_"):
				continue
			for event in InputMap.action_get_events(other):
				if event is InputEventKey and not (event.ctrl_pressed or event.alt_pressed or event.meta_pressed or event.shift_pressed) and (event.physical_keycode == key or event.keycode == key):
					used = true
		InputMap.add_action(action)
		if not used:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)

# A transfer must not consume movement still held for the previous actor.
static func movement_held() -> bool:
	for action in ["move_forward", "move_back", "move_left", "move_right"]:
		if InputMap.has_action(action) and Input.is_action_pressed(action):
			return true
	return false
