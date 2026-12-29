#!/usr/bin/env python3
"""Fail-closed headless tests, conservative per-system selection, stdlib-only watch."""
from __future__ import annotations
import argparse, datetime, fcntl, hashlib, json, os, re, shutil, signal, subprocess, sys, tempfile, time
from functools import partial
from pathlib import Path
import xml.etree.ElementTree as ET
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / '.test-results' / 'latest'
ANSI = re.compile(r'\x1b\[[0-9;]*m')
ERROR = re.compile(r'^\s*(?:SCRIPT ERROR|ERROR|FAIL):|\[Failed\]|\[ERROR\]|Nothing was run|Ignoring script .*does not extend GutTest',re.M)
DIAGNOSTIC = re.compile(r'^(SCRIPT ERROR|ERROR|FAIL):\s*(.+)$')
GODOT_FRAME = re.compile(r'(?:at:|\[\d+\])\s+(.+?) \(([^()]+):(\d+)\)')
ENV_01 = re.compile(
    r'^ERROR: Condition "ret != noErr" is true\. Returning: ""\n'
    r'[ \t]+at: get_system_ca_certificates \(platform/macos/os_macos\.mm:1015\)$', re.M)
ENV_01_REASON = 'ENV-01: macOS system CA certificates unavailable during import'
ALL = ['pistol','combat','missions','economy','territories','logistics','police','district','demo_block']
# Dependencies are deliberately conservative. Unknown source paths fall back to all.
GROUPS = {
 'toolkit':([],['test_toolkit_library','test_toolkit_roads','test_toolkit_buildings','test_toolkit_placement','test_toolkit_traffic','test_toolkit_district','test_toolkit_editing','test_toolkit_validation','test_toolkit_pipeline','test_playgrounds']),
 'ambient':([],['test_ambient_car','test_ambient_junction','test_ambient_population','test_ambient_roads','test_ambient_walk']),
 'ambient_session':([],['test_session_contracts']),
 'input':(['pistol','combat','missions'],['test_input_bindings','test_reload','test_character_motion','test_character_feedback','test_camera_follow']),
 'pistol':(['pistol','combat','missions','economy','logistics','police','district'],['test_reload','test_character_feedback','test_character_view']),
 'combat':(['combat','missions','logistics','district'],['test_reload','test_enemy_pursuit','test_character_motion','test_character_feedback','test_character_view','test_character_steps']),
 'driving':(['missions','police','district'],['test_port_map_lab','test_character_lab','test_vehicle_dynamics','test_camera_follow','test_character_motion','test_character_feedback','test_character_view','test_character_steps']),
 'port_map':([],['test_port_map']),
 'missions':(['missions','economy','district'],['test_session_contracts']),
 'economy':(['economy','logistics','territories'],['test_economy','test_economy_rules','test_session_contracts']),
 'territories':(['territories','logistics','district'],['test_territories','test_session_contracts']),
 'logistics':(['logistics','economy','district'],['test_economy','test_economy_rules','test_session_contracts']),
 'police':(['police','missions','economy','district'],['test_session_contracts']),
 'visual':(['demo_block','district'],['test_scene_loading','test_visual_contract']),
 'scenes':(ALL,['test_scene_loading']),
 'unit':([],['test_economy','test_input_bindings','test_reload','test_territories','test_economy_rules']),
}
EXACT = {
 'scripts/testing/asset_playground.gd':{'toolkit'},
 'tests/integration/test_playgrounds.gd':{'toolkit','visual'},
 'scenes/tests/character_lab.tscn':{'driving'},
 'scripts/testing/character_lab.gd':{'driving'},
 'tests/integration/test_character_lab.gd':{'driving'},
 'tests/integration/test_vehicle_dynamics.gd':{'driving'},
 'resources/toolkit/examples/character_yard.json':{'driving','toolkit'},
 'scenes/generated/character_yard.tscn':{'driving','toolkit'},
 'scripts/presentation/character_view.gd':{'pistol','combat','driving'},
 'tests/unit/test_character_view.gd':{'pistol','combat','driving'},
 'scripts/player.gd':{'pistol','combat','driving'}, 'scripts/car.gd':{'driving'},
 'scripts/enemy.gd':{'combat'}, 'scripts/pistol.gd':{'pistol'}, 'scripts/target.gd':{'pistol'},
 'scripts/mission_cargo.gd':{'missions'}, 'scripts/missions.gd':{'missions'},
 'scripts/economy.gd':{'economy'}, 'scripts/territories.gd':{'territories'},
 'scripts/logistics.gd':{'logistics'}, 'scripts/police.gd':{'police'},
 'scripts/management_ui.gd':{'economy'}, 'scripts/territory_map.gd':{'territories'},
 'scripts/logistics_ui.gd':{'logistics'}, 'scripts/core/economy_rules.gd':{'economy'},
 'scripts/core/input_bindings.gd':{'input','driving'},
 'scripts/core/vehicle_transfer.gd':{'input','driving','missions','visual'},
 'scripts/core/character_motion.gd':{'input','pistol','combat','driving'},
 'scripts/presentation/camera_follow.gd':{'input','driving','visual'},
 'scripts/presentation/camera_profile.gd':{'input','driving','visual','ambient_session'},
 'scripts/presentation/camera_settings.gd':{'input','driving','visual','ambient_session'},
 'resources/camera/default.tres':{'input','driving','visual','ambient_session'},
 'tests/unit/test_camera_follow.gd':{'input','driving','visual'},
 'scripts/core/character_step.gd':{'combat','driving'},
 'tests/unit/test_character_steps.gd':{'combat','driving'},
 'tests/unit/test_character_motion.gd':{'input','combat','driving'},
 'tests/unit/test_character_feedback.gd':{'input','pistol','combat','driving'},
 'scripts/core/enemy_navigation.gd':{'combat'},
 'resources/maps/port/port.json':{'port_map','visual'},
 'scripts/maps/port_map.gd':{'port_map'},
 'scripts/ambient/route_step.gd':{'ambient','ambient_session'},
 'scripts/ambient/junction_traffic.gd':{'ambient','ambient_session'},
 'scripts/ambient/port_population.gd':{'ambient','ambient_session'},
 'resources/maps/port/district.json':{'driving','visual'},
 'scripts/toolkit/road_builder.gd':{'toolkit','ambient','ambient_session'},
 'scripts/toolkit/traffic_builder.gd':{'toolkit','ambient','ambient_session'},
 'scenes/tests/population_session_lab.tscn':{'ambient_session'},
}
VISUAL = {'district_builder','demo_block','reference_street','street_architecture','street_surfaces','city_materials','city_mesh_batch','fire_escape','parked_vehicle','building_profile','modular_street_prop','contact_shadows','minimap'}

def path_selection(value):
    p = Path(value)
    if p.is_absolute():
        try:
            value = p.resolve().relative_to(ROOT).as_posix()
        except ValueError:
            return {'all'}, 'outside_repository'
    value = str(value).removeprefix('./')
    stem = Path(value).stem
    if value in EXACT:
        return EXACT[value], 'exact'
    if value == 'scenes/generated/port_district.tscn':
        return {'toolkit', 'driving'}, 'port_pilot_export'
    if value == 'scenes/tests/port_map_lab.tscn':
        return {'scenes', 'driving'}, 'port_pilot_lab'
    if (value.startswith(('scripts/toolkit/', 'addons/world_toolkit/', 'resources/toolkit/', 'scenes/generated/'))
            or stem.startswith('test_toolkit_') or value in {'dev', 'tools/dev.py'}):
        return {'toolkit'}, 'toolkit'
    if value.startswith(('assets/', 'resources/', 'scripts/presentation/', 'scripts/shaders/')) or stem in VISUAL:
        return {'visual'}, 'visual'
    if value.startswith('scenes/'):
        return {'scenes'}, 'scene'
    if value.startswith('tests/unit/'):
        return {'unit'}, 'unit_test'
    if value.startswith('tests/integration/'):
        return {'all'}, 'integration_test'
    if value.startswith('tests/') and stem.endswith('_smoke') and stem[:-6] in ALL:
        return {stem[:-6]}, 'smoke_test'
    if value == 'AGENTS.md' or value.endswith('.md'):
        return set(), 'documentation'
    return {'all'}, 'unmapped_path'


def groups_for(paths, *, reasons=None):
    groups = set()
    for path in paths:
        selected, rule = path_selection(path)
        if reasons is not None:
            reasons.append({'path': str(path), 'groups': sorted(selected), 'rule': rule})
        elif 'all' in selected:
            return {'all'}
        groups.update(selected)
    return {'all'} if 'all' in groups else groups or {'unit'}


def select(groups):
    if not groups or 'all' in groups: return ALL[:],None
    legacy=set(); gut=set()
    for group in groups:
        if group in GROUPS:
            a,b=GROUPS[group];legacy.update(a);gut.update(b)
        elif group in ALL: legacy.add(group)
        else: raise ValueError(f'Unknown suite: {group}')
    # Scene contracts are cheap relative to the gameplay suites and catch boot regressions.
    if groups != {'unit'}: gut.add('test_scene_loading')
    return [s for s in ALL if s in legacy],sorted(gut)
def gut_files(selected,groups,testroot=None):
    testroot=testroot or ROOT/'tests'
    files=sorted(p for folder in ('unit','integration') for p in (testroot/folder).rglob('test_*.gd'))
    if selected is None:return files
    missing=set(selected)-{p.stem for p in files}
    if missing:raise RuntimeError(f'Missing selected tests: {sorted(missing)}')
    # New/nested unit files run automatically; duplicate basenames run both files.
    return [p for p in files if p.stem in selected or ('unit' in groups and (testroot/'unit') in p.parents) or ('toolkit' in groups and p.stem.startswith('test_toolkit_'))]


def build_plan(groups):
    smoke, selected = select(groups)
    return {'mode': 'full' if selected is None else 'selected',
            'groups': sorted(groups or {'all'}), 'smoke': smoke,
            'planned_stages': ['import', 'gut', *smoke, 'runner']}, selected


def plan_gut_files(selected, groups):
    return [path.relative_to(ROOT).as_posix() for path in gut_files(selected, groups)]


def godot_path():
    candidates=[os.environ.get('GODOT_BIN'),shutil.which('godot'),shutil.which('godot4'),'/Applications/Godot.app/Contents/MacOS/Godot']
    for p in candidates:
        if p and Path(p).is_file() and os.access(p,os.X_OK):return str(p)
    raise RuntimeError('Godot not found. Set GODOT_BIN to a Godot 4.8 executable.')


def is_env_01(stage, output):
    clean = ANSI.sub('', output)
    remaining, matches = ENV_01.subn('', clean)
    return stage == 'import' and matches > 0 and not ERROR.search(remaining)


def validate(output,code,marker=None,xml=None,expected_scripts=None):
    clean=ANSI.sub('',output)
    if code != 0:return f'exit code {code}'
    if ERROR.search(clean):return 'engine, script, or assertion error in log'
    if re.search(r'WARNING:.*(?:leaked|still in use)',clean):return 'resource leak on shutdown'
    if marker and marker not in clean:return 'completion marker missing'
    if xml:
        try:
            doc=ET.parse(xml).getroot()
            count=int(doc.attrib.get('tests',0))
            if count<1 or int(doc.attrib.get('failures',0)) or int(doc.attrib.get('errors',0)):return 'empty or failing JUnit report'
            cases=list(doc.iter('testcase'))
            def executed(case):
                return case.find('skipped') is None and case.get('status') not in {'pending','skipped','notrun'}
            if len(cases)!=count or not any(executed(case) for case in cases):return 'empty, incomplete, or fully skipped JUnit report'
            if any(c.find(tag) is not None for c in cases for tag in ('failure','error')):return 'JUnit contains failed test cases'
            if expected_scripts:
                reported={suite.get('name') for suite in doc.iter('testsuite')
                          if any(executed(case) for case in suite.findall('testcase'))}
                if set(expected_scripts)-reported:return 'selected test scripts missing from JUnit report'
        except (OSError,ValueError,ET.ParseError):return 'missing or malformed JUnit report'
    return None

def execute(label,args,timeout,marker=None,xml=None,expected_scripts=None, *, summary=False):
    started = time.monotonic()
    reason = error_code = returncode = None
    try:
        process = subprocess.Popen(args, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                   text=True, errors='replace', start_new_session=True)
    except OSError as exc:
        output = reason = str(exc)
        error_code = 'process_start'
    else:
        try:
            output, _ = process.communicate(timeout=timeout)
        except (subprocess.TimeoutExpired, KeyboardInterrupt) as exc:
            reason = 'timeout' if isinstance(exc, subprocess.TimeoutExpired) else 'interrupted'
            try:
                os.killpg(process.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            output, _ = process.communicate()
        returncode = process.returncode
        clean = ANSI.sub('', output)
        if reason is None:
            reason = validate(output, returncode, marker, xml, expected_scripts)
            if is_env_01(label, clean):
                reason, error_code = ENV_01_REASON, 'env_01'
            elif reason is None and not clean.strip():
                reason = 'empty stage output'
            elif reason is None and label in ALL and not re.search(r'^PASS:', clean, re.M):
                reason = 'no executed smoke checks'
            elif reason is None and label == 'runner':
                summary = re.search(r'^Ran (\d+) tests? in [0-9.]+s$', clean, re.M)
                ok = re.search(r'^OK(?: \(skipped=(\d+)\))?$', clean, re.M)
                if not summary or not ok or int(summary[1]) <= int(ok[1] or 0):
                    reason = 'no completed Python tests'
    record = stage_record(label, args, started, output, reason, returncode, error_code)
    if not summary:
        print(('PASS' if record['passed'] else 'FAIL') +
              f' {label} ({record["seconds"]:.2f}s)' + (' — ' + reason if reason else ''), flush=True)
        if reason:
            print(ANSI.sub('', output)[-5000:], flush=True)
    return record


def stage_record(label, args, started, output, reason, returncode=None, error_code=None):
    log = OUT / (label + '.log')
    log.write_text(output)
    return {'name': label, 'passed': reason is None, 'reason': reason,
            'seconds': round(time.monotonic() - started, 3), 'log': str(log), 'command': args,
            'returncode': returncode, 'error_code': error_code}


def run(groups,timeout=60,skip_import=False, *, summary=False):
    OUT.mkdir(parents=True,exist_ok=True)
    with (OUT / '.lock').open('a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        for name in ('report.json', 'report.xml', 'gut.xml'):
            (OUT / name).unlink(missing_ok=True)
        return run_stages(groups, timeout, skip_import, summary=summary)


def run_stages(groups, timeout, skip_import, *, summary=False):
    started = time.monotonic()
    context = {'root': str(ROOT), 'python': sys.executable, 'godot': None,
               'timeout_seconds': timeout, 'skip_import': skip_import, 'input_fingerprint': None}
    planned = ['import', 'gut', 'runner']
    records = []
    run_stage = partial(execute, summary=True) if summary else execute
    complete = partial(finish, summary=True) if summary else finish
    try:
        plan, selected = build_plan(groups)
        planned = plan['planned_stages']
        context['input_fingerprint'] = input_fingerprint()
        try:
            godot = context['godot'] = godot_path()
        except RuntimeError as exc:
            records.append(stage_record('startup', [], started, str(exc), str(exc), error_code='godot_not_found'))
            return complete(records, groups, planned, context)

        base = [godot, '--headless', '--path', str(ROOT), '--fixed-fps', '60']
        if not skip_import:
            records.append(run_stage('import', [godot, '--headless', '--path', str(ROOT), '--editor', '--import', '--quit'],
                                     max(timeout, 120), marker='[ DONE ] first_scan_filesystem'))
            if not records[-1]['passed']:
                return complete(records, groups, planned, context)

        expected = plan_gut_files(selected, groups)
        xml = OUT / 'gut.xml'
        command = base + ['--script', 'addons/gut/gut_cmdln.gd', '-gexit', '-gdisable_colors', f'-gjunit_xml_file={xml}']
        if plan['mode'] == 'selected':
            command += ['-gconfig=', '-gtest=' + ','.join('res://' + path for path in expected)]
        records.append(run_stage('gut', command, timeout, marker='All tests passed!', xml=xml, expected_scripts=expected))
        for suite in plan['smoke']:
            if records[-1]['reason'] == 'interrupted' or records[-1].get('error_code') == 'process_start':
                break
            records.append(run_stage(suite, base + ['--script', f'res://tests/{suite}_smoke.gd'], timeout,
                                     marker='CHECKS COMPLETE; failures=0'))
        if records[-1]['reason'] != 'interrupted' and records[-1].get('error_code') != 'process_start':
            records.append(run_stage('runner', [sys.executable, '-m', 'unittest', 'discover', '-s', 'tools', '-p', 'test_*.py'], timeout))
        if all(r['passed'] for r in records) and input_fingerprint() != context['input_fingerprint']:
            return complete(records, groups, planned, context, incomplete='inputs changed during run')
    except KeyboardInterrupt:
        return complete(records, groups, planned, context, incomplete='interrupted')
    except (RuntimeError, ValueError, OSError) as exc:
        records.append(stage_record('runner_error', [], started, str(exc), str(exc)))
    return complete(records, groups, planned, context)


def diagnostics_from_log(output):
    clean = ANSI.sub('', output)
    lines = clean.splitlines()
    errors = []
    unknown = None
    for index, line in enumerate(lines):
        headline = DIAGNOSTIC.fullmatch(line.strip())
        if headline:
            frames = []
            undecoded = False
            for position in range(index + 1, len(lines)):
                entry = lines[position].strip()
                if entry.startswith('GDScript backtrace'):
                    continue
                frame = GODOT_FRAME.fullmatch(entry)
                if not frame:
                    undecoded = entry.startswith('at:') or re.match(r'^\[\d+\]', entry) is not None
                    break
                function, path, number = frame.groups()
                frames.append((function, path, int(number)))
            if frames and not undecoded:
                origin = frames[0]
                # Godot may repeat the origin in both the "at:" line and the backtrace.
                caller = next((frame for frame in frames[1:] if frame != origin), None)
                errors.append((*headline.groups(), origin, caller))
                continue
        if unknown is None and (ERROR.search(line) or line.startswith('Traceback (')):
            unknown = index
    if unknown is not None:
        excerpt = '\n'.join(lines[unknown:unknown + 4])[:400]
    else:
        excerpt = clean.strip()[-400:] if not errors else ''
    return errors, excerpt


def print_diagnostic_summary(records):
    groups = {}
    failures = []
    for record in records:
        if record['passed']:
            continue
        log = record['log']
        try:
            errors, excerpt = diagnostics_from_log(Path(log).read_text(errors='replace'))
        except OSError:
            errors, excerpt = [], ''
        failures.append((record['name'], record['reason'], log, excerpt))
        for error in errors:
            count, stages = groups.get(error, (0, {}))
            stages[record['name']] = None
            groups[error] = (count + 1, stages)

    affected = ', '.join(name for name, _, _, _ in failures) or 'none'
    group_label = 'error group' if len(groups) == 1 else 'error groups'
    print(f'Diagnostics: {len(groups)} {group_label}; affected stages: {affected}; '
          f'shortened: {"yes" if failures else "no"}', flush=True)
    for (kind, message, origin, caller), (count, stages) in groups.items():
        function, path, line = origin
        print(f'  {kind}: {message} — {path}:{line} ({function}); '
              f'{count} occurrences; stages: {", ".join(stages)}', flush=True)
        if caller:
            function, path, line = caller
            print(f'    First stack frame: {function} ({path}:{line})', flush=True)
    for name, reason, log, excerpt in failures:
        print(f'  {name}: {reason}. Full log: {log}', flush=True)
        if excerpt:
            print(f'    Log excerpt:\n{excerpt}', flush=True)


def finish(records, groups, planned, context, incomplete=None, *, summary=False):
    selection = sorted(groups or {'all'})
    ran = [r['name'] for r in records]
    missing = [stage for stage in planned if stage not in ran]
    skipped = ['import'] if context['skip_import'] and 'import' in missing else []
    failed = [r for r in records if not r['passed'] and r['reason'] != 'interrupted']
    interrupted = incomplete == 'interrupted' or any(r['reason'] == 'interrupted' for r in records)
    if interrupted:
        status, reason, code = 'partial', 'interrupted', 130
    elif failed:
        first = failed[0]
        error_code = first.get('error_code')
        status = 'environment_blocked' if error_code in {'godot_not_found', 'process_start', 'env_01'} else 'failed'
        reason = f'{first["name"]}: {first["reason"]}'
        code = 2 if error_code in {'godot_not_found', 'process_start'} or first['name'] == 'runner_error' else 1
    elif ran != planned or incomplete:
        status, code = 'partial', 1
        reason = incomplete or ('import skipped' if skipped else 'stage execution did not match plan')
    else:
        status, reason, code = ('passed_full' if 'all' in selection else 'passed_selected'), None, 0

    report = {'passed': code == 0, 'selection': selection, 'at': datetime.datetime.now().isoformat(),
              'results': records, 'status': status, 'reason': reason, 'planned_stages': planned,
              'missing_stages': missing, 'skipped_stages': skipped, 'context': context}
    junit_rows = records + [{'name': stage, 'passed': False, 'reason': 'stage skipped' if stage in skipped else 'stage not run',
                             'seconds': 0, 'log': ''} for stage in missing]
    if code and all(r['passed'] for r in junit_rows):
        junit_rows.append({'name': 'run', 'passed': False, 'reason': reason, 'seconds': 0, 'log': ''})
    root = ET.Element('testsuite', name='project', tests=str(len(junit_rows)),
                      failures=str(sum(not r['passed'] for r in junit_rows)))
    for r in junit_rows:
        item = ET.SubElement(root, 'testcase', name=r['name'], time=str(r['seconds']))
        if not r['passed']:
            ET.SubElement(item, 'failure', message=r['reason']).text = r['log']
    ET.ElementTree(root).write(OUT / 'report.xml.tmp', encoding='unicode', xml_declaration=True)
    (OUT / 'report.json.tmp').write_text(json.dumps(report, indent=2, ensure_ascii=False) + '\n')
    (OUT / 'report.xml.tmp').replace(OUT / 'report.xml')
    (OUT / 'report.json.tmp').replace(OUT / 'report.json')
    if summary:
        print_diagnostic_summary(records)
    detail = f' — {reason}' if reason else ''
    completed = sum(stage in ran for stage in planned)
    print(f'{"PASS" if code == 0 else "FAIL"}: {completed}/{len(planned)} stages, {status}{detail}. Report: {OUT/"report.json"}', flush=True)
    return code

def source_state():
    files=[]
    for folder in ['scripts','scenes','resources','assets','tests','tools','addons']:
        for p in (ROOT/folder).rglob('*'):
            if p.is_file() and p.suffix in {'.gd','.gdshader','.tscn','.tres','.png','.py','.json','.cfg'} and '__pycache__' not in p.parts:files.append(p)
    files += [ROOT/'project.godot',ROOT/'.gutconfig.json',ROOT/'dev',ROOT/'test']
    return {p.relative_to(ROOT).as_posix():(p.stat().st_mtime_ns,p.stat().st_size) for p in files}


def input_fingerprint():
    paths = set(source_state())
    if (ROOT / 'override.cfg').is_file():
        paths.add('override.cfg')
    digest = hashlib.sha256()
    for name in sorted(paths):
        digest.update(name.encode('utf-8') + b'\0')
        digest.update(hashlib.sha256((ROOT / name).read_bytes()).digest())
    return digest.hexdigest()


def doctor_godot():
    try:
        path = godot_path()
    except RuntimeError as exc:
        return {'status': 'missing', 'reason': str(exc)}
    try:
        probe = subprocess.run([path, '--version'], cwd=ROOT, text=True, errors='replace',
                               stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=5)
    except (OSError, subprocess.TimeoutExpired) as exc:
        return {'status': 'unavailable', 'path': path, 'reason': str(exc)}
    version = probe.stdout.strip()
    if probe.returncode != 0:
        return {'status': 'unavailable', 'path': path, 'reason': f'version probe exited with code {probe.returncode}'}
    if not re.fullmatch(r'\d+\.\d+\S*', version):
        return {'status': 'unavailable', 'path': path, 'reason': 'invalid Godot version output'}
    return {'status': 'available', 'path': path, 'version': version}


def doctor_results_directory():
    probe_dir = OUT
    try:
        while not probe_dir.exists() and not probe_dir.is_symlink() and probe_dir != probe_dir.parent:
            probe_dir = probe_dir.parent
        # Test write access without creating the results directory or changing any report.
        with tempfile.TemporaryFile(dir=probe_dir):
            pass
    except OSError as exc:
        return {'path': str(OUT), 'probe_directory': str(probe_dir), 'writable': False, 'reason': str(exc)}
    return {'path': str(OUT), 'probe_directory': str(probe_dir), 'writable': True}


def doctor_report():
    path = OUT / 'report.json'
    summary = {'path': str(path), 'freshness': 'unverifiable'}
    imported = {'stage': 'import', 'status': 'not_recorded', 'diagnosis': None}
    try:
        saved = path.read_bytes()
        report = json.loads(saved)
        if not isinstance(report, dict):
            raise ValueError('expected a JSON object')
    except FileNotFoundError:
        summary['freshness'] = 'missing'
        return summary, imported
    except (OSError, ValueError) as exc:
        summary['freshness_reason'] = str(exc)
        return summary, imported

    summary.update(status=report.get('status'), reason=report.get('reason'), at=report.get('at'))
    context = report.get('context')
    fingerprint = context.get('input_fingerprint') if isinstance(context, dict) else None
    if isinstance(fingerprint, str) and re.fullmatch(r'[0-9a-f]{64}', fingerprint):
        try:
            summary['freshness'] = 'fresh' if fingerprint == input_fingerprint() else 'stale'
        except OSError as exc:
            summary['freshness_reason'] = str(exc)
    else:
        summary['freshness_reason'] = 'saved input fingerprint unavailable'

    records = report.get('results')
    if isinstance(records, list):
        for record in records:
            if isinstance(record, dict) and record.get('name') == 'import':
                passed = record.get('passed')
                imported.update(status='passed' if passed is True else 'failed' if passed is False else 'not_recorded',
                                reason=record.get('reason'), log=record.get('log'))
                log = OUT / 'import.log'
                if passed is False and record.get('log') == str(log) and not log.is_symlink():
                    try:
                        if is_env_01('import', log.read_text(encoding='utf-8', errors='replace')) and path.read_bytes() == saved:
                            imported.update(diagnosis='env_01', diagnosis_detail=ENV_01_REASON)
                    except OSError:
                        pass
                break
    skipped = report.get('skipped_stages')
    if imported['status'] == 'not_recorded' and isinstance(skipped, list) and 'import' in skipped:
        imported['status'] = 'skipped'
    return summary, imported


def doctor():
    godot = doctor_godot()
    files = ('project.godot', '.gutconfig.json', 'addons/gut/gut_cmdln.gd', 'scenes/main.tscn')
    directories = ('resources', 'tests/unit', 'tests/integration')
    missing = [path for path in files if not (ROOT / path).is_file()]
    missing += [path for path in directories if not (ROOT / path).is_dir()]
    results = doctor_results_directory()
    report, imported = doctor_report()
    diagnostic = {'godot': godot, 'resources': {'missing': missing}, 'results_directory': results,
                  'report': report, 'import': imported}
    print(json.dumps(diagnostic, ensure_ascii=False, separators=(',', ':')))
    return 0 if godot['status'] == 'available' and not missing and results['writable'] else 2


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--suite',action='append',choices=['all',*GROUPS,*ALL],default=[])
    parser.add_argument('--changed',nargs='+',default=[])
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--watch',action='store_true',help='Run initial full tests, then relevant tests after source changes.')
    mode.add_argument('--plan',action='store_true',help='Print the selected test plan as JSON without running tests.')
    mode.add_argument('--doctor', action='store_true', help='Check the test environment and saved report without running tests.')
    parser.add_argument('--summary', action='store_true', help='Print grouped error diagnostics and links to full logs.')
    parser.add_argument('--timeout', type=float, help='Stage timeout in seconds (default: 60).')
    args=parser.parse_args()
    if args.plan and args.timeout is not None:
        parser.error('--plan cannot be used with --timeout')
    if args.doctor and (args.suite or args.changed or args.timeout is not None):
        parser.error('--doctor cannot be used with --suite, --changed or --timeout')
    if args.summary and (args.plan or args.doctor):
        parser.error('--summary cannot be used with --plan or --doctor')
    timeout = args.timeout if args.timeout is not None else 60
    try:
        if args.doctor:
            return doctor()
        if timeout<=0:parser.error('timeout must be positive')
        reasons = [] if args.plan else None
        groups = set(args.suite) | (groups_for(args.changed, reasons=reasons) if args.changed else set())
        if args.plan:
            plan, selected = build_plan(groups)
            if any('all' in path['groups'] for path in reasons):
                reason = 'fallback'
            elif 'all' in groups:
                reason = 'explicit_full'
            elif not groups:
                reason = 'default_full'
            elif not args.suite and all(not path['groups'] for path in reasons):
                reason = 'documentation_only'
            else:
                reason = 'matched'
            plan.update(gut_files=plan_gut_files(selected, groups), reason=reason,
                        requested_suites=args.suite, paths=reasons)
            print(json.dumps(plan, ensure_ascii=False, separators=(',', ':')))
            return 0
        launch = partial(run, summary=True) if args.summary else run
        if not args.watch:return launch(groups,timeout)
        state=source_state()
        launch(groups,timeout)
        print('Watching source files. Ctrl-C stops the watcher.',flush=True)
        while True:
            time.sleep(0.75); current=source_state()
            changed=[p for p in state.keys()|current.keys() if state.get(p)!=current.get(p)]
            if changed:
                time.sleep(0.35) # allow a short editor save burst to finish
                current=source_state();changed=[p for p in state.keys()|current.keys() if state.get(p)!=current.get(p)]
                state=current
                print('Changed: '+', '.join(changed),flush=True)
                launch(groups_for(changed),timeout)
    except KeyboardInterrupt:return 130
    except (RuntimeError,ValueError,OSError) as exc:
        print(f'FAIL: {exc}',file=sys.stderr);return 2
if __name__=='__main__':sys.exit(main())
