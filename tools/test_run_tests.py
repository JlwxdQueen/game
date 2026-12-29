import contextlib
import io
import json
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path
from unittest.mock import patch
import run_tests
from run_tests import ROOT, gut_files, groups_for, select, validate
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

    def test_port_topology_selects_its_test_for_resource_and_consumer(self):
        test = ROOT / 'tests/unit/test_port_map.gd'
        for path in ('resources/maps/port/port.json', 'scripts/maps/port_map.gd'):
            for value in (path, str(ROOT / path)):
                with self.subTest(path=value):
                    groups = groups_for([value])
                    self.assertNotIn('all', groups)
                    legacy, selected = select(groups)
                    self.assertIn(test, gut_files(selected, groups))
                    if path.startswith('resources/'):
                        visual_legacy, visual_selected = select({'visual'})
                        self.assertTrue(set(visual_legacy) <= set(legacy))
                        self.assertTrue(set(visual_selected) <= set(selected))

    def test_port_topology_selection_combines_with_other_paths(self):
        paths = ['resources/maps/port/port.json', 'scripts/maps/port_map.gd']
        groups = groups_for([*paths, 'scripts/economy.gd'])
        legacy, selected = select(groups)
        self.assertIsNotNone(selected)
        self.assertIn('test_port_map', selected)
        self.assertIn('test_visual_contract', selected)
        self.assertIn('test_economy', selected)
        self.assertIn('economy', legacy)
        self.assertEqual(groups_for([*paths, 'scripts/world.gd']), {'all'})

    def test_ambient_and_road_paths_select_their_consumers(self):
        cases = {
            'scripts/ambient/route_step.gd': (
                {'ambient', 'ambient_session'}, {'test_ambient_car', 'test_ambient_walk'}, set()),
            'scripts/ambient/junction_traffic.gd': (
                {'ambient', 'ambient_session'}, {'test_ambient_junction', 'test_ambient_population'}, set()),
            'scripts/ambient/port_population.gd': (
                {'ambient', 'ambient_session'}, {'test_ambient_population'}, set()),
            'resources/maps/port/district.json': (
                {'driving', 'visual'}, {'test_port_map_lab', 'test_visual_contract'},
                {'missions', 'police', 'district', 'demo_block'}),
            'scripts/toolkit/road_builder.gd': (
                {'toolkit', 'ambient', 'ambient_session'}, {'test_toolkit_roads', 'test_ambient_roads'}, set()),
            'scripts/toolkit/traffic_builder.gd': (
                {'toolkit', 'ambient', 'ambient_session'}, {'test_toolkit_traffic', 'test_ambient_roads'}, set()),
            'scenes/tests/population_session_lab.tscn': (
                {'ambient_session'}, set(), set()),
        }
        for path, (expected_groups, expected_gut, expected_smoke) in cases.items():
            with self.subTest(path=path):
                groups = groups_for([path])
                self.assertEqual(groups, expected_groups)
                legacy, selected = select(groups)
                self.assertEqual(set(legacy), expected_smoke)
                names = {p.stem for p in gut_files(selected, groups)}
                expected_gut = expected_gut | {'test_scene_loading'}
                if 'ambient_session' in expected_groups:
                    expected_gut.add('test_session_contracts')
                self.assertGreaterEqual(names, expected_gut)

    def test_ambient_and_road_selection_preserves_union_and_unknown_fallback(self):
        paths = ['scripts/ambient/route_step.gd', str(ROOT / 'resources/maps/port/district.json'),
                 'scripts/toolkit/road_builder.gd', 'scenes/tests/population_session_lab.tscn']
        groups = groups_for(paths)
        legacy, selected = select(groups)
        self.assertEqual(groups, {'ambient', 'ambient_session', 'driving', 'toolkit', 'visual'})
        self.assertEqual(set(legacy), {'missions', 'police', 'district', 'demo_block'})
        separate_files = set()
        for path in paths:
            path_groups = groups_for([path])
            _, path_selected = select(path_groups)
            separate_files.update(gut_files(path_selected, path_groups))
        self.assertEqual(set(gut_files(selected, groups)), separate_files)
        for path in ('scripts/district_layout.gd', 'scripts/ambient/unmapped.gd', 'scripts/world.gd'):
            with self.subTest(path=path):
                self.assertEqual(groups_for([*paths, path]), {'all'})

    def test_dependency_selection_includes_integration(self):
        legacy,gut=select(groups_for(['scripts/pistol.gd']))
        self.assertIn('police',legacy)
        self.assertIn('pistol',legacy);self.assertIn('missions',legacy);self.assertIn('logistics',legacy);self.assertIn('district',legacy);self.assertIn('test_scene_loading',gut)
    def test_unknown_suite_fails_instead_of_skipping(self):
        with self.assertRaises(ValueError):select({'typo'})
    def test_real_engine_zero_exit_error_is_rejected(self):
        import subprocess
        from run_tests import godot_path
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

    def test_selected_file_with_only_skipped_cases_is_not_a_pass(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / 'result.xml'
            p.write_text('<testsuites tests="2"><testsuite name="one" tests="1">'
                         '<testcase name="a"/></testsuite><testsuite name="two" tests="1">'
                         '<testcase name="b"><skipped/></testcase></testsuite></testsuites>')
            self.assertIsNone(validate('', 0, xml=p, expected_scripts=['one']))
            self.assertIsNotNone(validate('', 0, xml=p, expected_scripts=['one', 'two']))
    def test_new_and_nested_unit_files_are_selected_automatically(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);(root/'unit'/'nested').mkdir(parents=True);(root/'integration').mkdir()
            a=root/'unit'/'test_old.gd';a.touch()
            b=root/'unit'/'nested'/'test_new.gd';b.touch()
            self.assertEqual(gut_files(['test_old'],{'unit'},root),[b,a])
    def test_duplicate_test_basenames_are_both_included(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);(root/'unit').mkdir();(root/'integration').mkdir()
            a=root/'unit'/'test_same.gd';a.touch()
            b=root/'integration'/'test_same.gd';b.touch()
            self.assertEqual(set(gut_files(['test_same'],{'economy'},root)),{a,b})

    def test_toolkit_selection_includes_pipeline_and_scene_smoke(self):
        legacy,gut=select(groups_for(['scripts/toolkit/district_tool.gd']))
        self.assertEqual(legacy,[])
        self.assertIn('test_toolkit_pipeline',gut)
        self.assertIn('test_playgrounds',gut)
        self.assertEqual(groups_for(['scripts/testing/asset_playground.gd']), {'toolkit'})
        self.assertIn('test_scene_loading',gut)

    def test_watch_includes_tool_entrypoints_and_editor_plugin_config(self):
        from run_tests import source_state
        state=source_state()
        for path in ('dev','test','addons/world_toolkit/plugin.cfg'):
            self.assertIn(path,state)


class RunReportTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.output = Path(directory.name)
        for manager in (patch.object(run_tests, 'OUT', self.output),
                        patch.object(run_tests, 'godot_path', return_value='/fixture/godot'),
                        contextlib.redirect_stdout(io.StringIO())):
            manager.__enter__()
            self.addCleanup(manager.__exit__, None, None, None)

    def run_report(self, groups, expected_status, expected_code, stage=None, skip_import=False):
        def fake_execute(name, args, timeout, **kwargs):
            return {'name': name, 'passed': True, 'reason': None, 'seconds': 0,
                    'log': str(self.output / (name + '.log')), 'command': args,
                    **((stage or {}) if name == 'gut' else {})}

        with patch.object(run_tests, 'execute', side_effect=fake_execute):
            self.assertEqual(run_tests.run(groups, skip_import=skip_import), expected_code)
        self.assert_report(expected_status, expected_code)

    def assert_report(self, status, code):
        report = json.loads((self.output / 'report.json').read_text())
        junit = ET.parse(self.output / 'report.xml').getroot()
        self.assertEqual(report['status'], status)
        self.assertEqual(report['passed'], code == 0)
        self.assertEqual(int(junit.attrib['tests']), len(junit.findall('testcase')))
        self.assertEqual(int(junit.attrib['failures']), len(junit.findall('testcase/failure')))
        self.assertEqual(junit.find('testcase/failure') is None, code == 0)
        return report

    def test_import_may_not_be_skipped_for_success(self):
        self.run_report({'unit'}, 'partial', 1, skip_import=True)
        report = self.assert_report('partial', 1)
        self.assertIn('import', report['planned_stages'])
        self.assertEqual(report['skipped_stages'], ['import'])
        self.assertNotIn('import', [record['name'] for record in report['results']])

    def test_missing_stage_with_successful_records_is_partial(self):
        self.run_report({'unit'}, 'partial', 1, {'name': 'unexpected'})

    def test_missing_binary_replaces_previous_success(self):
        (self.output / 'report.json').write_text('{"passed":true}')
        (self.output / 'gut.xml').write_text('<testsuites tests="1"/>')
        with patch.object(run_tests, 'godot_path', side_effect=RuntimeError('Godot not found')):
            self.assertEqual(run_tests.run({'unit'}), 2)
        report = self.assert_report('environment_blocked', 2)
        self.assertIn('Godot not found', report['reason'])
        self.assertFalse((self.output / 'gut.xml').exists())

    def test_complete_full_and_selected_reports(self):
        for groups, status in ((set(), 'passed_full'), ({'unit'}, 'passed_selected')):
            with self.subTest(status=status):
                self.run_report(groups, status, 0)
                report = self.assert_report(status, 0)
                self.assertEqual(report['planned_stages'], [rec['name'] for rec in report['results']])
                self.assertRegex(report['context']['input_fingerprint'], '^[0-9a-f]{64}$')

    def test_report_for_failed_and_interrupted_stages(self):
        for reason, status, code in (('timeout', 'failed', 1),
                                     ('empty or failing JUnit report', 'failed', 1),
                                     ('unknown engine error', 'failed', 1),
                                     ('interrupted', 'partial', 130)):
            with self.subTest(reason=reason):
                self.run_report({'unit'}, status, code, {'passed': False, 'reason': reason})
                self.assertIn(reason, self.assert_report(status, code)['reason'])

    def test_empty_or_apparently_successful_stage_output_is_rejected(self):
        for label, output, marker in (('import', '', None),
                                      ('district', 'CHECKS COMPLETE; failures=0', 'CHECKS COMPLETE; failures=0'),
                                      ('runner', 'Ran 0 tests in 0.000s\n\nOK', None),
                                      ('runner', 'Ran 1 test in 0.000s\n\nOK (skipped=1)', None)):
            with self.subTest(stage=label, output=output):
                result = run_tests.execute(label, [sys.executable, '-c', f'print({output!r})'], 10, marker=marker)
                self.assertEqual(result['returncode'], 0)
                self.assertFalse(result['passed'])

    def test_godot_that_cannot_start_is_environment_blocked(self):
        with patch.object(run_tests, 'godot_path', return_value=str(self.output / 'absent')):
            self.assertEqual(run_tests.run({'unit'}), 2)
        report = self.assert_report('environment_blocked', 2)
        self.assertEqual(report['results'][0]['error_code'], 'process_start')
        self.assertIn('runner', report['missing_stages'])

    def test_env_01_requires_import_stage_and_exact_signature(self):
        signature = ('ERROR: Condition "ret != noErr" is true. Returning: ""\n'
                     '   at: get_system_ca_certificates (platform/macos/os_macos.mm:1015)')
        actual_execute = run_tests.execute
        for label, output, blocked in (('import', signature, True),
                                       ('import', signature.replace('1015', '1016'), False),
                                       ('import', signature + '\nSCRIPT ERROR: unrelated failure', False),
                                       ('gut', signature, False)):
            with self.subTest(stage=label, output=output):
                def execute(name, *args, **kwargs):
                    if name != label:
                        return {'name': name, 'passed': True, 'reason': None, 'seconds': 0, 'log': ''}
                    return actual_execute(name, [sys.executable, '-c', f'print({output!r})'], 10)

                with patch.object(run_tests, 'execute', side_effect=execute):
                    self.assertEqual(run_tests.run({'unit'}), 1)
                report = self.assert_report('environment_blocked' if blocked else 'failed', 1)
                self.assertIn(label, report['reason'])

    def test_input_changes_during_run_make_report_partial(self):
        with patch.object(run_tests, 'input_fingerprint', side_effect=['old', 'new']):
            self.run_report({'unit'}, 'partial', 1)
        self.assertEqual(self.assert_report('partial', 1)['reason'], 'inputs changed during run')


class PlanTests(unittest.TestCase):
    def read_plan(self, *args):
        stdout = io.StringIO()
        with (patch.object(sys, 'argv', ['test', *args, '--plan']),
              patch.object(run_tests, 'godot_path') as godot,
              patch.object(run_tests.subprocess, 'Popen') as process,
              contextlib.redirect_stdout(stdout)):
            self.assertEqual(run_tests.main(), 0)
        godot.assert_not_called()
        process.assert_not_called()
        return json.loads(stdout.getvalue())

    def test_plan_covers_default_mixed_and_fallback_selection(self):
        full = self.read_plan()
        self.assertEqual(full['mode'], 'full')
        self.assertEqual(full['reason'], 'default_full')
        self.assertEqual(full['planned_stages'], ['import', 'gut', *full['smoke'], 'runner'])
        port = 'resources/maps/port/port.json'
        ambient = 'scripts/ambient/route_step.gd'
        mixed = self.read_plan('--suite', 'unit', '--changed', port, ambient)
        self.assertEqual(mixed['groups'], ['ambient', 'ambient_session', 'port_map', 'unit', 'visual'])
        self.assertEqual(mixed['requested_suites'], ['unit'])
        self.assertEqual(mixed['paths'][0], {'path': port, 'groups': ['port_map', 'visual'], 'rule': 'exact'})
        fallback = self.read_plan('--changed', 'scripts/unmapped.gd', ambient)
        self.assertEqual(fallback['groups'], ['all'])
        self.assertEqual(fallback['reason'], 'fallback')
        self.assertEqual(fallback['paths'][0]['rule'], 'unmapped_path')
        self.assertEqual(fallback['gut_files'], full['gut_files'])
        self.assertEqual(self.read_plan('--suite', 'all')['reason'], 'explicit_full')
        self.assertEqual(self.read_plan('--changed', 'README.md')['groups'], ['unit'])
        self.assertEqual(self.read_plan('--changed', str(Path(ROOT.anchor) / 'not_a_project_file'))['paths'][0]['rule'],
                         'outside_repository')

    def test_plan_matches_actual_stage_and_gut_arguments_and_keeps_reports(self):
        for path in ('resources/maps/port/port.json', 'scripts/ambient/route_step.gd'):
            with self.subTest(path=path), tempfile.TemporaryDirectory() as directory:
                out = Path(directory) / 'latest'
                out.mkdir()
                old_reports = {'report.json': b'previous report', 'report.xml': b'previous JUnit',
                               'gut.xml': b'previous GUT'}
                for name, value in old_reports.items():
                    (out / name).write_bytes(value)
                calls = []

                def fake_execute(name, args, timeout, **kwargs):
                    calls.append((name, args, kwargs))
                    return dict(name=name, passed=True, reason=None, seconds=0, log='', command=args)

                with patch.object(run_tests, 'OUT', out):
                    plan = self.read_plan('--changed', path)
                    self.assertEqual({p.name: p.read_bytes() for p in out.iterdir()}, old_reports)
                    with (patch.object(run_tests, 'godot_path', return_value='/fixture/godot'),
                          patch.object(run_tests, 'input_fingerprint', return_value='unchanged'),
                          patch.object(run_tests, 'execute', side_effect=fake_execute),
                          contextlib.redirect_stdout(io.StringIO())):
                        self.assertEqual(run_tests.run(groups_for([path])), 0)
                self.assertEqual([name for name, _, _ in calls], plan['planned_stages'])
                _, gut_args, gut_options = calls[1]
                self.assertEqual(gut_options['expected_scripts'], plan['gut_files'])
                self.assertIn('-gtest=' + ','.join('res://' + p for p in plan['gut_files']), gut_args)

    def test_plan_rejects_execution_only_flags_without_creating_reports(self):
        for flags in (['--watch'], ['--timeout', '10']):
            with self.subTest(flags=flags), tempfile.TemporaryDirectory() as directory:
                output = Path(directory) / 'latest'
                with (patch.object(run_tests, 'OUT', output),
                      patch.object(sys, 'argv', ['test', '--plan', *flags]),
                      contextlib.redirect_stderr(io.StringIO()),
                      self.assertRaises(SystemExit) as exc):
                    run_tests.main()
                self.assertEqual(exc.exception.code, 2)
                self.assertFalse(output.exists())


class DoctorTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.output = self.root / '.test-results/latest'
        self.report = self.output / 'report.json'
        self.log = self.output / 'import.log'
        self.fingerprint = 'a' * 64
        for path in ('project.godot', '.gutconfig.json', 'addons/gut/gut_cmdln.gd', 'scenes/main.tscn'):
            file = self.root / path
            file.parent.mkdir(parents=True, exist_ok=True)
            file.touch()
        for path in ('resources', 'tests/unit', 'tests/integration'):
            (self.root / path).mkdir(parents=True, exist_ok=True)
        for manager in (patch.object(run_tests, 'ROOT', self.root),
                        patch.object(run_tests, 'OUT', self.output),
                        patch.object(run_tests, 'input_fingerprint', lambda: self.fingerprint)):
            manager.__enter__()
            self.addCleanup(manager.__exit__, None, None, None)

    def read_doctor(self, code=0, godot='/fixture/godot'):
        stdout = io.StringIO()
        version = run_tests.subprocess.CompletedProcess([], 0, stdout='4.8.stable.official.test\n')
        with (patch.object(sys, 'argv', ['test', '--doctor']),
              patch.object(run_tests, 'godot_path', side_effect=None if godot else RuntimeError('Godot not found'),
                           return_value=godot),
              patch.object(run_tests.subprocess, 'run', return_value=version) as command,
              patch.object(run_tests, 'run') as test_run,
              contextlib.redirect_stdout(stdout)):
            self.assertEqual(run_tests.main(), code)
        test_run.assert_not_called()
        if godot:
            command.assert_called_once()
            self.assertEqual(command.call_args.args[0], [godot, '--version'])
            self.assertLessEqual(command.call_args.kwargs['timeout'], 5)
        else:
            command.assert_not_called()
        return json.loads(stdout.getvalue())

    def write_report(self, results=(), **fields):
        self.output.mkdir(parents=True, exist_ok=True)
        self.report.write_text(json.dumps({'status': 'failed', 'passed': False, 'results': list(results), **fields}))

    def test_doctor_checks_freshness_without_touching_reports(self):
        self.assertEqual(self.read_doctor()['report']['freshness'], 'missing')
        self.assertFalse(self.output.exists())
        self.write_report()
        self.assertEqual(self.read_doctor()['report']['freshness'], 'unverifiable')
        self.write_report(context={'input_fingerprint': self.fingerprint})
        previous = self.report.read_bytes()
        self.assertEqual(self.read_doctor()['report']['freshness'], 'fresh')
        self.fingerprint = 'b' * 64
        self.assertEqual(self.read_doctor()['report']['freshness'], 'stale')
        self.assertEqual(self.report.read_bytes(), previous)

    def test_doctor_reports_godot_resources_and_output_blockers(self):
        self.assertEqual(self.read_doctor(code=2, godot=None)['godot']['status'], 'missing')
        (self.root / 'scenes/main.tscn').unlink()
        self.output.parent.touch()
        result = self.read_doctor(code=2)
        self.assertEqual(result['resources']['missing'], ['scenes/main.tscn'])
        self.assertFalse(result['results_directory']['writable'])

    def test_doctor_requires_failed_import_and_exact_saved_env_01_signature(self):
        signature = ('ERROR: Condition "ret != noErr" is true. Returning: ""\n'
                     '   at: get_system_ca_certificates (platform/macos/os_macos.mm:1015)\n')
        record = {'name': 'import', 'passed': False, 'reason': 'engine error', 'log': str(self.log)}
        for name, passed, output, diagnosis in (
                ('import', False, signature, 'env_01'),
                ('import', False, signature.replace('1015', '1016'), None),
                ('import', False, signature + 'SCRIPT ERROR: other failure\n', None),
                ('import', True, signature, None),
                ('gut', False, signature, None)):
            with self.subTest(stage=name, passed=passed, diagnosis=diagnosis, output=output):
                self.write_report([{**record, 'name': name, 'passed': passed}])
                self.log.write_text(output)
                result = self.read_doctor()['import']
                self.assertEqual(result['diagnosis'], diagnosis)
                if diagnosis:
                    self.assertEqual(result['stage'], 'import')
                    self.assertEqual(result['log'], str(self.log))
                    self.assertIn('macOS system CA certificates', result['diagnosis_detail'])
                elif name == 'import' and not passed:
                    self.assertEqual(result['reason'], 'engine error')
        self.report.unlink()
        self.assertIsNone(self.read_doctor()['import']['diagnosis'])

    def test_doctor_preserves_a_failed_import_when_its_log_is_unavailable(self):
        self.write_report([{'name': 'import', 'passed': False, 'reason': 'engine error',
                            'log': str(self.log)}])
        result = self.read_doctor()['import']
        self.assertEqual(result['status'], 'failed')
        self.assertEqual(result['reason'], 'engine error')
        self.assertIsNone(result['diagnosis'])

    def test_doctor_separates_skipped_import_from_an_unreadable_report(self):
        self.write_report(skipped_stages=['import'])
        self.assertEqual(self.read_doctor()['import']['status'], 'skipped')
        self.report.write_text('broken JSON')
        self.assertEqual(self.read_doctor()['report']['freshness'], 'unverifiable')

    def test_doctor_rejects_test_selection_and_execution_flags(self):
        for flags in (['--plan'], ['--watch'], ['--suite', 'unit'],
                      ['--changed', 'project.godot'], ['--timeout', '10']):
            with (self.subTest(flags=flags), patch.object(sys, 'argv', ['test', '--doctor', *flags]),
                  contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit) as exc):
                run_tests.main()
            self.assertEqual(exc.exception.code, 2)


class SummaryTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.output = Path(directory.name)
        isolated = patch.object(run_tests, 'OUT', self.output)
        isolated.start()
        self.addCleanup(isolated.stop)

    @staticmethod
    def diagnostic(line=42, caller='call_a', color=False, path='res://scripts/problem.gd'):
        header = 'SCRIPT ERROR: test failure'
        if color:
            header = '\x1b[31m' + header + '\x1b[0m'
        return (f'{header}\n   at: fail ({path}:{line})\n'
                '   GDScript backtrace (most recent call first):\n'
                f'       [0] fail ({path}:{line})\n'
                f'       [1] {caller} (res://scripts/caller.gd:9)\n')

    def run_stages(self, outputs, summary):
        stdout = io.StringIO()
        with contextlib.redirect_stdout(stdout):
            records = [
                run_tests.execute(name, [sys.executable, '-c', f'print({output!r}, end="")'],
                                  10, summary=summary)
                for name, output in outputs
            ]
            code = run_tests.finish(records, {'visual'}, [name for name, _ in outputs],
                                    {'skip_import': False}, summary=summary)
        return code, stdout.getvalue(), json.loads((self.output / 'report.json').read_text())

    def test_summary_deduplicates_across_stages_without_merging_different_locations_or_stacks(self):
        first = self.diagnostic(color=True)
        same_location_frame = self.diagnostic().replace(
            'call_a (res://scripts/caller.gd:9)', 'same_line_caller (res://scripts/problem.gd:42)')
        inputs = [('gut', first * 15),
                  ('district', self.diagnostic() * 15 + self.diagnostic(line=43)
                   + self.diagnostic(caller='call_b') + self.diagnostic(path='res://scripts/other.gd')
                   + same_location_frame)]
        normal_code, normal, baseline = self.run_stages(inputs, False)
        summary_code, summary, report = self.run_stages(inputs, True)
        self.assertEqual((normal_code, summary_code), (1, 1))
        self.assertIn('5 error groups', summary)
        self.assertEqual(summary.count('SCRIPT ERROR: test failure'), 5)
        self.assertIn('30 occurrences; stages: gut, district', summary)
        self.assertIn('problem.gd:43', summary)
        self.assertIn('other.gd:42', summary)
        self.assertIn('call_b', summary)
        self.assertIn('same_line_caller', summary)
        self.assertNotIn('\x1b', summary)
        self.assertLess(len(summary.encode()), len(normal.encode()))
        for key in ('status', 'passed', 'reason', 'planned_stages', 'missing_stages'):
            self.assertEqual(report[key], baseline[key])
        self.assertEqual((self.output / 'gut.log').read_text(), first * 15)
        self.assertEqual((self.output / 'district.log').read_text(), inputs[1][1])

    def test_summary_shows_unknown_fragment_timeout_and_success(self):
        stdout = io.StringIO()
        with contextlib.redirect_stdout(stdout):
            record = run_tests.execute('runner', [sys.executable, '-c',
                                       'import time; print("stuck here", flush=True); time.sleep(3)'],
                                       0.3, summary=True)
            code = run_tests.finish([record], {'unit'}, ['runner'], {'skip_import': False}, summary=True)
        self.assertEqual(code, 1)
        self.assertIn('timeout', stdout.getvalue())
        self.assertIn('stuck here', stdout.getvalue())
        self.assertIn(str(self.output / 'runner.log'), stdout.getvalue())
        code, output, report = self.run_stages([('import', 'scan complete\n')], True)
        self.assertEqual(code, 0)
        self.assertIn('0 error groups', output)
        self.assertEqual(report['status'], 'passed_selected')

    def test_summary_preserves_unknown_diagnostics_alongside_recognized_errors(self):
        code, output, _ = self.run_stages([('gut', self.diagnostic() + '   [Failed]: unknown assertion\n')], True)
        self.assertEqual(code, 1)
        self.assertIn('1 error group', output)
        self.assertIn('[Failed]: unknown assertion', output)

    def test_summary_cli_rejects_non_running_modes(self):
        for mode in ('--plan', '--doctor'):
            with (self.subTest(mode=mode), patch.object(sys, 'argv', ['test', mode, '--summary']),
                  contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit) as exc):
                run_tests.main()
            self.assertEqual(exc.exception.code, 2)
