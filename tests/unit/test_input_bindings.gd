extends "res://addons/gut/test.gd"
const World = preload("res://scripts/world.gd")
var world: Node3D
var saved_events: Array[InputEvent] = []
func before_each() -> void:
	world = autofree(World.new())
	world.configure_inputs()
	saved_events.assign(InputMap.action_get_events("fire"))
func after_each() -> void:
	InputMap.action_erase_events("fire")
	for event in saved_events:
		InputMap.action_add_event("fire",event)
func test_repeated_configuration_does_not_duplicate_bindings() -> void:
	var initial := InputMap.action_get_events("move_forward").size()
	world.configure_inputs()
	assert_eq(InputMap.action_get_events("move_forward").size(),initial)
func test_existing_empty_fire_action_receives_default_mouse_binding() -> void:
	InputMap.action_erase_events("fire")
	world.configure_inputs()
	var found := false
	for event in InputMap.action_get_events("fire"):
		found = found or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)
	assert_true(found,"An existing empty fire action must not silently disable the pistol")

func test_custom_fire_mapping_is_not_replaced_or_extended() -> void:
	InputMap.action_erase_events("fire")
	var custom := InputEventKey.new()
	custom.physical_keycode = KEY_F
	InputMap.action_add_event("fire",custom)
	world.configure_inputs()
	assert_eq(InputMap.action_get_events("fire").size(),1)
	assert_eq((InputMap.action_get_events("fire")[0] as InputEventKey).physical_keycode,KEY_F)

func test_camera_defaults_are_idempotent_and_preserve_custom_mapping() -> void:
	var events := InputMap.action_get_events("camera_mode")
	assert_eq(events.size(), 1)
	assert_eq((events[0] as InputEventKey).physical_keycode, KEY_C)
	InputMap.action_erase_events("camera_mode")
	var custom := InputEventKey.new()
	custom.physical_keycode = KEY_F
	InputMap.action_add_event("camera_mode", custom)
	world.configure_inputs()
	world.configure_inputs()
	assert_eq(InputMap.action_get_events("camera_mode").size(), 1)
	assert_eq((InputMap.action_get_events("camera_mode")[0] as InputEventKey).physical_keycode, KEY_F)
	InputMap.action_erase_events("camera_mode")
	for event in events:
		InputMap.action_add_event("camera_mode", event)

func test_removed_walking_camera_actions_do_not_claim_custom_fire() -> void:
	for action in ["camera_recenter", "camera_turn_left", "camera_turn_right"]:
		assert_false(InputMap.has_action(action))
		# Clean up obsolete actions left by a prior runtime configuration.
		InputMap.add_action(action)
	InputMap.action_erase_events("fire")
	var custom := InputEventKey.new()
	custom.physical_keycode = KEY_F
	InputMap.action_add_event("fire", custom)
	world.configure_inputs()
	for action in ["camera_recenter", "camera_turn_left", "camera_turn_right"]:
		assert_false(InputMap.has_action(action))
	assert_eq(InputMap.action_get_events("fire").size(), 1)
	assert_eq((InputMap.action_get_events("fire")[0] as InputEventKey).physical_keycode, KEY_F)
