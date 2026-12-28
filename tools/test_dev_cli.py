"""Real CLI contracts: JSON failures, immutable failed output and manual preservation."""
import hashlib,json,subprocess,tempfile,unittest
import contextlib
import io
import sys
from pathlib import Path
from unittest.mock import patch
import dev as dev_cli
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
        self.assertEqual(len(result['assets']),9)
        self.assertEqual({a['model'] for a in result['assets'] if 'model' in a},set(range(8)))
        hero=next(a for a in result['assets'] if a['id']=='hero_sedan')
        self.assertEqual(hero['path'],'res://scenes/props/hero_sedan.tscn')
        self.assertNotIn('model',hero)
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


class ToolkitSummaryTests(unittest.TestCase):
    def invoke(self, command, stdout, returncode):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            output = io.StringIO()
            reply = subprocess.CompletedProcess([], returncode, stdout=stdout)
            with contextlib.ExitStack() as stack:
                stack.enter_context(patch.object(dev_cli, 'ROOT', root))
                stack.enter_context(patch.object(dev_cli, 'godot_path', return_value='/fixture/godot'))
                stack.enter_context(patch.object(sys, 'argv', ['dev', command, 'input', '--summary']))
                run = stack.enter_context(patch.object(dev_cli.subprocess, 'run', return_value=reply))
                stack.enter_context(contextlib.redirect_stdout(output))
                code = dev_cli.main()
            result = json.loads(output.getvalue())
            self.assertNotIn('--summary', run.call_args.args[0])
            self.assertTrue(result['shortened'])
            report_path = Path(result['full_report'])
            self.assertEqual(report_path.parent, root / '.toolkit-cache/reports')
            return code, result, json.loads(report_path.read_text())

    def test_summary_preserves_counts_and_accounts_for_all_warnings(self):
        warnings = [{'node': str(i), 'message': 'same text'} for i in range(4)]
        report = {'ok': True, 'counts': {'nodes': 40}, 'errors': [], 'warnings': [*warnings, warnings[0]]}
        code, result, full = self.invoke('validate-scene', 'TOOLKIT_RESULT ' + json.dumps(report), 0)
        self.assertEqual(code, 0)
        self.assertEqual(full, report)
        self.assertEqual(result['counts'], report['counts'])
        self.assertEqual((result['warning_count'], result['unique_warning_count']), (5, 4))
        self.assertEqual(result['warnings'], warnings[:3])

    def test_summary_keeps_traffic_counts_and_validated_failure_code(self):
        report = {'ok': False, 'nodes': [{'id': 'a'}], 'edges': [], 'errors': [{'message': 'Disconnected'}]}
        code, result, full = self.invoke('traffic', 'TOOLKIT_RESULT ' + json.dumps(report), 1)
        self.assertEqual(code, 1)
        self.assertEqual(full, report)
        self.assertEqual(result['counts'], {'nodes': 1, 'edges': 0})
        self.assertEqual(result['errors'], report['errors'])
        self.assertEqual((result['error_count'], result['unique_error_count']), (1, 1))

    def test_summary_rejects_bad_protocol_responses(self):
        good = 'TOOLKIT_RESULT {"ok":true}'
        for raw, returncode in (('no marker', 0), (good + '\n' + good, 0), (good, 1),
                                ('TOOLKIT_RESULT [true]', 0), ('TOOLKIT_RESULT {bad', 0),
                                ('ERROR: engine failure\n' + good, 0)):
            with self.subTest(raw=raw, returncode=returncode):
                code, result, full = self.invoke('plan', raw, returncode)
                self.assertEqual(code, 1)
                self.assertFalse(result['ok'])
                self.assertIn('error', result)
                self.assertEqual(full['log'], raw)


class BacklogCLITests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.index = self.root / 'docs/backlog/INDEX.md'
        self.index.parent.mkdir(parents=True)
        self.index.write_text('| Задача | Приоритет | Размер | Статус | Прямые зависимости |\n'
                              '|---|---|---|---|---|\n')
        (self.root / 'input.gd').touch()
        (self.root / 'DECISIONS.md').write_text('## Действующие решения\n\n| O14 | Approved | Details |\n\n'
                                                '## Требует решения разработчика\n\n| O15 | Scope? | Details |\n\n'
                                                '## Архив\n\n| O16 | Unclear | Details |\n')

    def row(self, key, status, deps=()):
        with self.index.open('a') as file:
            file.write(f'| [{key} Example]({key}.md) | P1 | S | {status} | {", ".join(deps) or "—"} |\n')

    def card(self, key, status, deps=(), *, legacy=False, acceptance=True, primary='input.gd'):
        self.row(key, status, deps)
        if legacy:
            block = f'P1 · S · {status} · Зависимости — {", ".join(deps) or "нет"}.'
        else:
            doc = {'id': key, 'status': status, 'role': 'tools', 'depends_on': list(deps),
                   'paths': {'primary': [primary], 'related': [], 'protected': []}, 'context': [],
                   'verification': {'suites': [], 'references': []}}
            block = f'```json backlog\n{json.dumps(doc)}\n```'
        body = '\n\n**Приёмка.** Existing contract' if acceptance else ''
        path = self.index.parent / f'{key}.md'
        path.write_text(f'# {key} · Example\n\n{block}{body}\n')
        return path

    def invoke(self, action, code=0):
        stdout = io.StringIO()
        with contextlib.ExitStack() as stack:
            stack.enter_context(patch.object(dev_cli, 'ROOT', self.root))
            stack.enter_context(patch.object(dev_cli, 'godot_path', side_effect=AssertionError('unexpected Godot')))
            stack.enter_context(patch.object(dev_cli.subprocess, 'run', side_effect=AssertionError('unexpected process')))
            stack.enter_context(patch.object(sys, 'argv', ['dev', 'backlog', action]))
            stack.enter_context(contextlib.redirect_stdout(stdout))
            self.assertEqual(dev_cli.main(), code, stdout.getvalue())
        return json.loads(stdout.getvalue())

    def test_backlog_checks_and_explains_direct_and_root_blockers(self):
        self.card('MAP-01', 'Done', legacy=True)
        self.card('MAP-02', 'Blocked', ('MAP-01', 'O15'))
        self.card('MAP-03', 'Blocked', ('MAP-02', 'O16'), legacy=True)
        self.card('MAP-04', 'Blocked')
        self.card('EFF-01', 'Ready', ('MAP-01', 'O14'))
        before = {p: p.read_bytes() for p in self.root.rglob('*') if p.is_file()}
        self.assertTrue(self.invoke('check')['ok'])
        self.assertEqual([task['id'] for task in self.invoke('next')['ready']], ['EFF-01'])
        result = self.invoke('blockers')
        tasks = {task['id']: task for task in result['blocked']}
        self.assertEqual(tasks['MAP-03']['blocked_by'], ['MAP-02', 'O16'])
        self.assertEqual(tasks['MAP-03']['root_blockers'], ['O15', 'O16'])
        self.assertEqual(tasks['MAP-03']['metadata'], 'legacy')
        self.assertEqual(tasks['MAP-04']['reason'], 'declared_blocked')
        self.assertEqual(result['decisions']['O15']['status'], 'open')
        self.assertEqual(result['decisions']['O16']['status'], 'unknown')
        self.assertEqual({p: p.read_bytes() for p in self.root.rglob('*') if p.is_file()}, before)

    def test_backlog_rejects_bad_graph_and_never_recommends_false_ready(self):
        self.card('EFF-01', 'Ready', ('MAP-01',))
        self.card('MAP-01', 'Blocked', ('MAP-02',))
        self.card('MAP-02', 'Blocked', ('MAP-01',), primary='absent.gd')
        self.card('NPC-01', 'Blocked', ('O99',), acceptance=False)
        self.row('ERR-01', 'Ready')
        self.row('MAP-02', 'Blocked')
        card = self.card('ERR-02', 'Blocked')
        card.write_text(card.read_text().replace('"Blocked"', '"Ready"'))
        self.card('ERR-03', 'Ready', ('O16',))
        check = self.invoke('check', code=1)
        self.assertFalse(check['ok'])
        self.assertGreaterEqual({error['code'] for error in check['errors']},
                                {'duplicate_id', 'missing_card', 'missing_path', 'missing_dependency',
                                 'cycle', 'status_mismatch', 'missing_acceptance', 'ready_with_blockers'})
        self.assertEqual(self.invoke('next', code=1)['ready'], [])

    def test_backlog_checks_metadata_and_markdown_references(self):
        invalid = self.card('EFF-01', 'Blocked')
        invalid.write_text(invalid.read_text().replace('{"id":', '{broken'))
        card = self.card('EFF-02', 'Blocked', ('O15',))
        card.write_text(card.read_text().replace('"context": []', '"context": ["DECISIONS.md#missing"]')
                        .replace('"suites": []', '"suites": ["unknown"]')
                        .replace('"depends_on": ["O15"]', '"depends_on": ["O14"]'))
        errors = self.invoke('check', code=1)['errors']
        self.assertEqual({error['code'] for error in errors},
                         {'invalid_metadata', 'missing_path', 'unknown_suite', 'dependency_mismatch'})
