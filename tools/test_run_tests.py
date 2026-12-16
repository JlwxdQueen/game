import tempfile,unittest
from pathlib import Path
from run_tests import validate,groups_for,select
class RunnerTests(unittest.TestCase):
    def test_zero_exit_with_engine_error_is_failure(self):
        self.assertIsNotNone(validate('SCRIPT ERROR: bad script\nCHECKS COMPLETE; failures=0',0))
    def test_incomplete_run_is_failure(self):
        self.assertIsNotNone(validate('PASS: first assertion',0,marker='CHECKS COMPLETE; failures=0'))
    def test_empty_xml_is_failure(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'result.xml';p.write_text('<testsuites tests="0" failures="0"/>')
            self.assertIsNotNone(validate('All tests passed!',0,xml=p))
    def test_failed_or_missing_xml_is_failure(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'result.xml';p.write_text('<testsuites tests="3" failures="1"/>')
            self.assertIsNotNone(validate('',0,xml=p))
            p.unlink();self.assertIsNotNone(validate('',0,xml=p))
    def test_valid_completion_is_success(self):
        self.assertIsNone(validate('CHECKS COMPLETE; failures=0',0,marker='CHECKS COMPLETE; failures=0'))
    def test_unmapped_file_runs_everything(self):
        self.assertEqual(groups_for(['scripts/world.gd']),{'all'})
    def test_dependency_selection_includes_integration(self):
        legacy,gut=select(groups_for(['scripts/pistol.gd']))
        self.assertIn('police',legacy)
        self.assertIn('pistol',legacy);self.assertIn('missions',legacy);self.assertIn('logistics',legacy);self.assertIn('district',legacy);self.assertIn('test_scene_loading',gut)
    def test_unknown_suite_fails_instead_of_skipping(self):
        with self.assertRaises(ValueError):select({'typo'})
    def test_real_engine_zero_exit_error_is_rejected(self):
        import subprocess
        from run_tests import ROOT,godot_path
        result=subprocess.run([godot_path(),'--headless','--path',str(ROOT),'--script','res://tests/fixtures/exit_zero_error.gd'],capture_output=True,text=True,timeout=15)
        self.assertEqual(result.returncode,0)
        self.assertIn('EXPECTED_RUNNER_SELF_TEST_ERROR',result.stdout+result.stderr)
        self.assertIsNotNone(validate(result.stdout+result.stderr,result.returncode))
    def test_missing_selected_script_is_failure(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'result.xml';p.write_text('<testsuites tests="1"><testsuite name="one"><testcase name="case"/></testsuite></testsuites>')
            self.assertIsNotNone(validate('',0,xml=p,expected_scripts=['one','two']))
    def test_timeout_terminates_process(self):
        import contextlib,io,sys
        from run_tests import OUT,execute
        OUT.mkdir(parents=True,exist_ok=True)
        with contextlib.redirect_stdout(io.StringIO()):
            result=execute('expected-timeout',[sys.executable,'-c','import time; time.sleep(3)'],0.03)
        self.assertFalse(result['passed']);self.assertEqual(result['reason'],'timeout')
    def test_fully_skipped_xml_is_not_a_pass(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'result.xml';p.write_text('<testsuites tests="1"><testsuite name="one" tests="1"><testcase name="case"><skipped/></testcase></testsuite></testsuites>')
            self.assertIsNotNone(validate('',0,xml=p))
    def test_new_and_nested_unit_files_are_selected_automatically(self):
        from run_tests import gut_files
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);(root/'unit'/'nested').mkdir(parents=True);(root/'integration').mkdir()
            a=root/'unit'/'test_old.gd';a.touch()
            b=root/'unit'/'nested'/'test_new.gd';b.touch()
            self.assertEqual(gut_files(['test_old'],{'unit'},root),[b,a])
    def test_duplicate_test_basenames_are_both_included(self):
        from run_tests import gut_files
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);(root/'unit').mkdir();(root/'integration').mkdir()
            a=root/'unit'/'test_same.gd';a.touch()
            b=root/'integration'/'test_same.gd';b.touch()
            self.assertEqual(set(gut_files(['test_same'],{'economy'},root)),{a,b})

    def test_toolkit_selection_includes_pipeline_and_scene_smoke(self):
        legacy,gut=select(groups_for(['scripts/toolkit/district_tool.gd']))
        self.assertEqual(legacy,[])
        self.assertIn('test_toolkit_pipeline',gut)
        self.assertIn('test_scene_loading',gut)

    def test_watch_includes_tool_entrypoints_and_editor_plugin_config(self):
        from run_tests import source_state
        state=source_state()
        for path in ('dev','test','addons/world_toolkit/plugin.cfg'):
            self.assertIn(path,state)
