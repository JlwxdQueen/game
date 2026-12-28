"""Asset-specific bridge: run on the saved hero_sedan.blend before native export."""
import json
from pathlib import Path
import bpy

root = Path(__file__).resolve().parents[2]
output = root / '.toolkit-cache/hero-sedan/mesh.json'
output.parent.mkdir(parents=True, exist_ok=True)
materials = ('Hero | Fleet panels', 'Hero | Fascia and hubcaps', 'Hero | Rubber')
collection = bpy.data.collections['Hero Sedan 1991']
parts = []
for obj in collection.objects:
    if obj.type != 'MESH' or len(obj.data.materials) != 1 or obj.modifiers:
        raise ValueError(f'{obj.name}: expected an applied, single-material mesh')
    if obj.matrix_world.to_3x3().determinant() <= 0:
        raise ValueError(f'{obj.name}: apply mirrored transforms before export')
    mesh = obj.data
    material = next(i for i, name in enumerate(materials) if mesh.materials[0].name.startswith(name))
    mesh.calc_loop_triangles()
    normal_matrix = obj.matrix_world.to_3x3().inverted().transposed()
    vertices, normals, uv, colors = [], [], [], []
    for tri in mesh.loop_triangles:
        normal = (normal_matrix @ tri.normal).normalized()
        for loop_index in reversed(tri.loops):  # Godot uses clockwise front faces.
            point = obj.matrix_world @ mesh.vertices[mesh.loops[loop_index].vertex_index].co
            texcoord = mesh.uv_layers.active.data[loop_index].uv
            vertices.extend((point.x, point.z, -point.y))
            normals.extend((normal.x, normal.z, -normal.y))
            uv.extend((texcoord.x, 1 - texcoord.y))
            colors.extend(mesh.color_attributes['Tint'].data[loop_index].color_srgb)
    parts.append(dict(name=obj.name, material=material, vertices=vertices, normals=normals, uv=uv, colors=colors))
output.write_text(json.dumps(parts))
print(f'Hero sedan: {sum(len(p["vertices"]) // 9 for p in parts)} triangles → {output}')
