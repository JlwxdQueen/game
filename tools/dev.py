#!/usr/bin/env python3
"""Compact, fail-closed interface to the same API used by the editor dock."""
import json, subprocess, sys
from run_tests import ROOT, godot_path, validate

def main():
    try:
        args = sys.argv[1:]
        review = args[:2] == ['showcase', 'review']
        graphical = review or args[:1] == ['capture']
        command = [godot_path(), *([] if graphical else ['--headless']), '--path', str(ROOT),
                   '--script', 'res://scripts/toolkit/cli.gd', '--', *args]
        run = subprocess.run(command, cwd=ROOT, text=True, stdout=subprocess.PIPE,
                             stderr=subprocess.STDOUT, timeout=600 if review else 120)
        reports = [line.removeprefix('TOOLKIT_RESULT ') for line in run.stdout.splitlines() if line.startswith('TOOLKIT_RESULT ')]
        error = validate(run.stdout, 0, marker='TOOLKIT_RESULT ')
        report = json.loads(reports[0]) if len(reports)==1 else {}
        consistent = run.returncode in (0,1) and isinstance(report.get('ok'),bool) and report['ok'] == (run.returncode==0)
        if len(reports) != 1 or error or not consistent:
            print(json.dumps({'ok':False,'error':error or 'missing, duplicate or inconsistent completion report','returncode':run.returncode,'log':run.stdout},ensure_ascii=False))
            return 1
        print(json.dumps(report,ensure_ascii=False,indent=2))
        return 0 if report.get('ok') else 1
    except (OSError, RuntimeError, subprocess.TimeoutExpired, ValueError) as error:
        print(json.dumps({'ok':False,'error':str(error)},ensure_ascii=False))
        return 1
if __name__ == '__main__':
    sys.exit(main())
