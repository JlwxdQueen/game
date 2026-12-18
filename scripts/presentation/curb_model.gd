extends MeshInstance3D

# The editor scans PackedScenes before OBJ and texture imports on a fresh checkout.
# Toolkit instantiates them after import and bakes both references into the export.
@export_file("*.obj") var model_path: String

func _ready() -> void:
	mesh = load(model_path)
	material_override = load("res://assets/models/curb/enamel.tres")
