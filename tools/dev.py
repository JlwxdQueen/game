#!/usr/bin/env python3
"""Compact, fail-closed interface to the same API used by the editor dock."""
import json, subprocess, sys
from run_tests import ROOT, godot_path, validate

def main():
    try:
        command = [godot_path(), '--headless', '--path', str(ROOT), '--script', 'res://scripts/toolkit/cli.gd', '--', *sys.argv[1:]]
        run = subprocess.run(command, cwd=ROOT, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120)
        reports = [line.removeprefix('TOOLKIT_RESULT ') for line in run.stdout.splitlines() if line.startswith('TOOLKIT_RESULT ')]
        error = validate(run.stdout, run.returncode, marker='TOOLKIT_RESULT ')
        if len(reports) != 1 or error:
            print(json.dumps({'ok':False,'error':error or 'missing/duplicate report','log':run.stdout},ensure_ascii=False))
            return 1
        report = json.loads(reports[0])
        print(json.dumps(report,ensure_ascii=False,indent=2))
        return 0 if report.get('ok') else 1
    except (OSError, RuntimeError, subprocess.TimeoutExpired, ValueError) as error:
        print(json.dumps({'ok':False,'error':str(error)},ensure_ascii=False))
        return 1
if __name__ == '__main__':
    sys.exit(main())
