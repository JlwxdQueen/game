extends SceneTree
# Infrastructure fixture, never a gameplay test. The parent test expects rejection.
func _initialize() -> void:
	push_error("EXPECTED_RUNNER_SELF_TEST_ERROR")
	quit(0)
