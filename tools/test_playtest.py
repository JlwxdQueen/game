import hashlib
import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import playtest


class PlaytestTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory(prefix='project with spaces ')
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        for scene in playtest.SCENES.values():
            path = self.root / scene
            path.parent.mkdir(parents=True, exist_ok=True)
            path.touch()
        (self.root / '.godot/imported').mkdir(parents=True)
        for name, value in [('ROOT', self.root), ('godot_path', lambda: '/Godot with spaces')]:
            patcher = patch.object(playtest, name, value)
            patcher.start()
            self.addCleanup(patcher.stop)

    def test_launch_uses_absolute_project_and_current_scene_without_editor(self):
        for name, scene in playtest.SCENES.items():
            with patch.object(playtest.subprocess, 'call', return_value=0) as call:
                self.assertEqual(playtest.launch([name]), 0)
                command = call.call_args.args[0]
                self.assertEqual(command[:3], ['/Godot with spaces', '--path', str(self.root)])
                self.assertEqual(command[-1], 'res://' + scene)
                self.assertNotIn('--editor', command)
                self.assertNotIn('--headless', command)
                self.assertEqual(call.call_args.kwargs['cwd'], self.root)

    def test_missing_scene_unknown_environment_and_engine_failure(self):
        with patch.object(playtest.subprocess, 'call', return_value=-6) as call:
            self.assertEqual(playtest.launch(['unknown']), 2)
            self.assertFalse(call.called)
            self.assertEqual(playtest.launch(['district']), 134)
            (self.root / playtest.SCENES['assets']).unlink()
            call.reset_mock()
            self.assertEqual(playtest.launch(['assets']), 1)
            self.assertFalse(call.called)

    def test_missing_godot_has_nonzero_status(self):
        with patch.object(playtest, 'godot_path', side_effect=RuntimeError('Godot not found')):
            self.assertEqual(playtest.launch(['assets']), 1)

    def test_import_only_for_missing_or_changed_assets(self):
        cache = self.root / '.godot/imported'
        source = self.root / 'assets' / 'new texture.png'
        source.parent.mkdir()
        source.write_bytes(b'original')
        self.assertTrue(playtest.import_required(self.root))
        resource = 'res://assets/new texture.png'
        key = hashlib.md5(resource.encode()).hexdigest()
        dest = cache / f'{source.name}-{key}.ctex'
        source.with_name(source.name + '.import').write_text(
            'dest_files=' + json.dumps(['res://' + dest.relative_to(self.root).as_posix()]))
        dest.touch()
        digest = cache / f'{source.name}-{key}.md5'
        digest.write_text(f'source_md5="{hashlib.md5(source.read_bytes()).hexdigest()}"')
        self.assertFalse(playtest.import_required(self.root))
        source.write_bytes(b'updated')
        self.assertTrue(playtest.import_required(self.root))
        with patch.object(playtest.subprocess, 'run') as importer, \
                patch.object(playtest.subprocess, 'call') as game:
            importer.return_value.returncode = 1
            importer.return_value.stdout = 'ERROR: failed'
            self.assertEqual(playtest.launch(['assets']), 1)
            game.assert_not_called()
