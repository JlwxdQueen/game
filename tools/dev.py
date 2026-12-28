#!/usr/bin/env python3
"""Compact, fail-closed interface to the same API used by the editor dock."""
import json
import subprocess
import sys
import tempfile
from run_tests import ROOT, godot_path, validate

SUMMARY_COMMANDS = {'plan', 'traffic', 'validate-scene'}
TRAFFIC_COLLECTIONS = ('nodes', 'edges', 'lanes', 'spawns', 'parking', 'routes')
DIAGNOSTIC_LIMIT = 3


def read_reply(run):
    marker = 'TOOLKIT_RESULT '
    reports = [line.removeprefix(marker) for line in run.stdout.splitlines() if line.startswith(marker)]
    error = validate(run.stdout, 0, marker=marker)
    report = json.loads(reports[0]) if len(reports) == 1 else {}
    consistent = (run.returncode in (0, 1) and isinstance(report, dict)
                  and isinstance(report.get('ok'), bool) and report['ok'] == (run.returncode == 0))
    if len(reports) != 1 or error or not consistent:
        return {'ok': False, 'error': error or 'missing, duplicate or inconsistent completion report',
                'returncode': run.returncode, 'log': run.stdout}, False
    return report, True


def summarize(report, command):
    counts = report.get('counts', {})
    if command == 'traffic':
        counts = {name: len(report[name]) for name in TRAFFIC_COLLECTIONS if isinstance(report.get(name), list)}
    result = {'ok': report['ok'], 'counts': counts, 'shortened': True}
    for key in ('error', 'returncode'):
        if key in report:
            result[key] = report[key]
    for kind in ('error', 'warning'):
        entries = report.get(kind + 's', [report[kind]] if kind in report else [])
        if not isinstance(entries, list):
            entries = [entries]
        unique = {}
        for entry in entries:
            unique.setdefault(json.dumps(entry, sort_keys=True, ensure_ascii=False), entry)
        result[kind + '_count'] = len(entries)
        result['unique_' + kind + '_count'] = len(unique)
        result[kind + 's'] = list(unique.values())[:DIAGNOSTIC_LIMIT]
    directory = ROOT / '.toolkit-cache' / 'reports'
    directory.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(mode='w', encoding='utf-8', dir=directory,
                                     prefix=f'{command}-', suffix='.json', delete=False) as handle:
        json.dump(report, handle, ensure_ascii=False, indent=2)
        handle.write('\n')
    result['full_report'] = handle.name
    return result


def main():
    args = sys.argv[1:]
    if args[:1] == ['playtest']:
        from playtest import launch
        return launch(args[1:])
    if args[:1] == ['backlog']:
        from backlog import backlog_result
        report = backlog_result(ROOT, args[1:])
        print(json.dumps(report, ensure_ascii=False, separators=(',', ':')))
        return 0 if report['ok'] else 1
    summary = '--summary' in args
    if summary:
        if args[0] not in SUMMARY_COMMANDS or args.count('--summary') != 1:
            print(json.dumps({'ok': False, 'error': '--summary is accepted once for plan, traffic or validate-scene'}))
            return 1
        args.remove('--summary')
    run = None
    validated = False
    try:
        review = args[:2] == ['showcase', 'review']
        graphical = review or args[:1] == ['capture']
        command = [godot_path(), *([] if graphical else ['--headless']), '--path', str(ROOT),
                   '--script', 'res://scripts/toolkit/cli.gd', '--', *args]
        run = subprocess.run(command, cwd=ROOT, text=True, stdout=subprocess.PIPE,
                             stderr=subprocess.STDOUT, timeout=600 if review else 120)
        report, validated = read_reply(run)
    except (OSError, RuntimeError, subprocess.TimeoutExpired, ValueError) as error:
        report = {'ok': False, 'error': str(error)}
        if summary and run is not None:
            report.update(log=run.stdout, returncode=run.returncode)
        elif summary and isinstance(error, subprocess.TimeoutExpired) and error.stdout:
            report['log'] = error.stdout.decode('utf-8', errors='replace')
    try:
        if summary:
            print(json.dumps(summarize(report, args[0]), ensure_ascii=False, separators=(',', ':')))
        else:
            print(json.dumps(report, ensure_ascii=False, indent=2 if validated else None))
    except OSError as error:
        print(json.dumps({'ok': False, 'error': str(error)}, ensure_ascii=False))
        return 1
    return 0 if report['ok'] else 1


if __name__ == '__main__':
    sys.exit(main())
