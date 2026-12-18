"""Real CLI contracts: JSON failures, immutable failed output and manual preservation."""
import hashlib,json,subprocess,tempfile,unittest
from pathlib import Path
from run_tests import ROOT

class ToolkitCLI(unittest.TestCase):
    def invoke(self,*args,expected=0):
        run=subprocess.run([str(ROOT/'dev'),*args],cwd=ROOT,text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=20)
        self.assertEqual(run.returncode,expected,run.stdout)
        result=json.loads(run.stdout)
        self.assertEqual(result['ok'],expected==0,result)
        self.assertNotIn('log',result,result)
        return result
    def test_asset_catalog_uses_existing_vehicle_scenes(self):
        result=self.invoke('assets','vehicles')
        self.assertEqual(len(result['assets']),8)
        self.assertEqual({a['model'] for a in result['assets']},set(range(8)))
    def test_missing_and_malformed_configs_return_compact_errors(self):
        self.invoke('validate','res://.toolkit-cache/does-not-exist.json',expected=1)
        (ROOT/'.toolkit-cache').mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(dir=ROOT/'.toolkit-cache') as folder:
            path=Path(folder)/'bad.json';path.write_text('{no json')
            self.invoke('validate',str(path),expected=1)
    def test_failed_build_does_not_change_existing_scene(self):
        (ROOT/'.toolkit-cache').mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(dir=ROOT/'.toolkit-cache') as folder:
            path=Path(folder);level=path/'level.tscn'
            level.write_bytes((ROOT/'scenes/generated/toolkit_block.tscn').read_bytes())
            before=hashlib.sha256(level.read_bytes()).hexdigest()
            config=path/'bad.json';config.write_text(json.dumps({'roads':[{'id':'diagonal','points':[[0,0],[4,9]]}]}))
            output='res://'+level.relative_to(ROOT).as_posix()
            self.invoke('build',str(config),output,expected=1)
            self.assertEqual(hashlib.sha256(level.read_bytes()).hexdigest(),before)
    def test_cli_regeneration_keeps_manual_node_and_validates_native_scene(self):
        (ROOT/'.toolkit-cache').mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(dir=ROOT/'.toolkit-cache') as folder:
            level=Path(folder)/'level.tscn'
            content=(ROOT/'scenes/generated/toolkit_block.tscn').read_text()
            level.write_text(content+'\n[node name="KeepMe" type="Node3D" parent="Manual"]\nposition = Vector3(44, 0, 44)\n')
            output='res://'+level.relative_to(ROOT).as_posix()
            self.invoke('build','res://resources/toolkit/examples/residential.json',output)
            self.assertIn('name="KeepMe"',level.read_text())
            self.invoke('validate-scene',output)
