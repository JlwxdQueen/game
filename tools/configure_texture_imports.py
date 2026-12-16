"""Run after Godot's initial import to enable distance filtering for game textures."""
from pathlib import Path
root=Path(__file__).resolve().parents[1]/'assets/textures'
for path in root.rglob('*.png.import'):
    text=path.read_text().replace('mipmaps/generate=false','mipmaps/generate=true')
    if path.name=='road_paint.png.import':
        text=text.replace('mipmaps/preserve_alpha_test_coverage=false','mipmaps/preserve_alpha_test_coverage=true').replace('mipmaps/alpha_test_threshold=0.5','mipmaps/alpha_test_threshold=0.25')
    path.write_text(text)
