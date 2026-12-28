"""Launch current project scenes directly, with no editor or test runner."""
import hashlib
import json
import re
import subprocess
import tempfile
from pathlib import Path

from run_tests import ROOT, godot_path

SCENES = {
    'assets': 'scenes/playtest/asset_playground.tscn',
    'district': 'scenes/playtest/district_playground.tscn',
    'character': 'scenes/tests/character_lab.tscn',
    'driving': 'scenes/tests/driving_lab.tscn',
}


# Current project imports live in assets/. Detect missing/new content using the
# Godot cache rather than invoking an editor scan on every launch.
IMPORTABLE = {'.png', '.jpg', '.jpeg', '.webp', '.svg', '.glb', '.gltf', '.obj',
              '.ogg', '.wav', '.mp3', '.ttf', '.otf'}


def import_required(root):
    cache = root / '.godot/imported'
    if not cache.is_dir():
        return True
    for source in (root / 'assets').rglob('*'):
        if not source.is_file() or source.suffix.lower() not in IMPORTABLE:
            continue
        sidecar = source.with_name(source.name + '.import')
        if not sidecar.is_file():
            return True
        match = re.search(r'^dest_files=(.+)$', sidecar.read_text(), re.M)
        if not match:
            return True
        try:
            destinations = json.loads(match[1])
        except ValueError:
            return True
        if not destinations or any(not (root / dest.removeprefix('res://')).is_file()
                                   for dest in destinations):
            return True
        resource = 'res://' + source.relative_to(root).as_posix()
        key = hashlib.md5(resource.encode()).hexdigest()
        digest = cache / f'{source.name}-{key}.md5'
        # Godot may touch metadata during checkout/import without changing pixels.
        if not digest.is_file() or f'source_md5="{hashlib.md5(source.read_bytes()).hexdigest()}"' not in digest.read_text():
            return True
    return False


def launch(args):
    if len(args) != 1 or args[0] not in SCENES:
        print('Usage: ./dev playtest {' + '|'.join(SCENES) + '}')
        return 2
    scene = SCENES[args[0]]
    try:
        if not (ROOT / scene).is_file():
            raise RuntimeError(f'Missing playtest scene: {scene}')
        godot = godot_path()
        # Game progress is in-memory; keep engine logs out of the normal game session.
        with tempfile.TemporaryDirectory(prefix='game-playtest-') as directory:
            log = str(Path(directory) / 'godot.log')
            if import_required(ROOT):
                print('Importing new or missing resources (one-time, no editor window)…', flush=True)
                result = subprocess.run([godot, '--headless', '--path', str(ROOT),
                                         '--log-file', log, '--editor', '--import', '--quit'],
                                        cwd=ROOT, timeout=180, text=True,
                                        stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
                if result.returncode or re.search(r'^\s*(?:SCRIPT ERROR|ERROR):', result.stdout, re.M) or import_required(ROOT):
                    print(result.stdout)
                    raise RuntimeError('Godot import failed or resources are still missing.')
            print(f'Launching {args[0]} — close the game window to finish.', flush=True)
            code = subprocess.call([godot, '--path', str(ROOT), '--log-file',
                                    log, 'res://' + scene], cwd=ROOT)
            if code:
                print(f'Godot exited with code {code}. See the terminal output above.')
            return code if code >= 0 else 128 - code
    except (OSError, RuntimeError, subprocess.TimeoutExpired) as error:
        print(f'Playtest: {error}')
        return 1
    except KeyboardInterrupt:
        return 130
