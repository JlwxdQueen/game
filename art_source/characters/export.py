"""Run on harbor.blend in Blender 5.3 with --python. Keep the GLB import sidecar."""
from pathlib import Path

import bpy

source = Path(bpy.data.filepath)
if source.name != "harbor.blend":
    raise ValueError("Open art_source/characters/harbor.blend first")
scene = bpy.context.scene
scene.frame_set(1)
rig = scene.objects["Adult"]
mesh = scene.objects["Harbor"]
assert len(rig.data.bones) == 22 and mesh.find_armature() == rig
assert mesh.active_material.name == "HarborFabricV1"
mesh.data.calc_loop_triangles()
assert len(mesh.data.loop_triangles) <= 4000
assert all(abs(sum(g.weight for g in v.groups) - 1) < 1e-5 and len(v.groups) <= 4
           for v in mesh.data.vertices)
for obj in scene.objects:
    obj.select_set(obj in (mesh, rig))
root = source.parents[2]
atlas = next(n.image for n in mesh.active_material.node_tree.nodes if n.type == "TEX_IMAGE")
assert tuple(atlas.size) == (512, 512)
atlas.save(filepath=str(root / "assets/textures/characters/harbor.png"), save_copy=True)
result = bpy.ops.export_scene.gltf(
    filepath=str(root / "scenes/characters/harbor.glb"),
    use_active_scene=True, use_selection=True, export_animations=False, export_yup=True,
)
assert "FINISHED" in result
