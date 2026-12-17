#!/usr/bin/env python3
"""Fail-closed headless tests, conservative per-system selection, stdlib-only watch."""
from __future__ import annotations
import argparse, datetime, json, os, re, shutil, signal, subprocess, sys, time
from pathlib import Path
import xml.etree.ElementTree as ET
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / '.test-results' / 'latest'
ANSI = re.compile(r'\x1b\[[0-9;]*m')
ERROR = re.compile(r'^\s*(?:SCRIPT ERROR|ERROR|FAIL):|\[Failed\]|\[ERROR\]|Nothing was run|Ignoring script .*does not extend GutTest',re.M)
ALL = ['pistol','combat','missions','economy','territories','logistics','police','district','demo_block']
# Dependencies are deliberately conservative. Unknown source paths fall back to all.
GROUPS = {
 'toolkit':([],['test_toolkit_library','test_toolkit_roads','test_toolkit_buildings','test_toolkit_placement','test_toolkit_traffic','test_toolkit_district','test_toolkit_editing','test_toolkit_validation','test_toolkit_pipeline']),
 'input':(['pistol','combat','missions'],['test_input_bindings','test_reload']),
 'pistol':(['pistol','combat','missions','economy','logistics','police','district'],['test_reload']),
 'combat':(['combat','missions','logistics','district'],['test_reload','test_enemy_pursuit']),
 'driving':(['missions','police','district'],['test_port_map_lab']),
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
 'scripts/player.gd':{'pistol','combat','driving'}, 'scripts/car.gd':{'driving'},
 'scripts/enemy.gd':{'combat'}, 'scripts/pistol.gd':{'pistol'}, 'scripts/target.gd':{'pistol'},
 'scripts/mission_cargo.gd':{'missions'}, 'scripts/missions.gd':{'missions'},
 'scripts/economy.gd':{'economy'}, 'scripts/territories.gd':{'territories'},
 'scripts/logistics.gd':{'logistics'}, 'scripts/police.gd':{'police'},
 'scripts/management_ui.gd':{'economy'}, 'scripts/territory_map.gd':{'territories'},
 'scripts/logistics_ui.gd':{'logistics'}, 'scripts/core/economy_rules.gd':{'economy'},
 'scripts/core/input_bindings.gd':{'input'},
 'scripts/core/enemy_navigation.gd':{'combat'},
}
VISUAL = {'district_builder','demo_block','reference_street','street_architecture','street_surfaces','city_materials','city_mesh_batch','fire_escape','parked_vehicle','building_profile','modular_street_prop','contact_shadows','minimap'}
def groups_for(paths):
    groups=set()
    for value in paths:
        p=Path(value)
        if p.is_absolute():
            try: value=p.resolve().relative_to(ROOT).as_posix()
            except ValueError: return {'all'}
        value=str(value).removeprefix('./')
        stem=Path(value).stem
        if value in {"resources/maps/port/district.json","scenes/generated/port_district.tscn","scenes/tests/port_map_lab.tscn"}: groups.add("driving")
        if value.startswith(('scripts/toolkit/','addons/world_toolkit/','resources/toolkit/','scenes/generated/')) or stem.startswith('test_toolkit_') or value in {'dev','tools/dev.py'}: groups.add('toolkit')
        elif value in EXACT: groups.update(EXACT[value])
        elif value.startswith(('assets/','resources/','scripts/presentation/','scripts/shaders/')) or stem in VISUAL: groups.add('visual')
        elif value.startswith('scenes/'): groups.add('scenes')
        elif value.startswith('tests/unit/'): groups.add('unit')
        elif value.startswith('tests/integration/'): return {'all'}
        elif value.startswith('tests/') and stem.endswith('_smoke') and stem[:-6] in ALL: groups.add(stem[:-6])
        elif value in {'AGENTS.md'} or value.endswith('.md'): continue
        else: return {'all'}
    return groups or {'unit'}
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
def godot_path():
    candidates=[os.environ.get('GODOT_BIN'),shutil.which('godot'),shutil.which('godot4'),'/Applications/Godot.app/Contents/MacOS/Godot']
    for p in candidates:
        if p and Path(p).is_file() and os.access(p,os.X_OK):return str(p)
    raise RuntimeError('Godot not found. Set GODOT_BIN to a Godot 4.8 executable.')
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
            if len(cases)!=count or not any(c.find('skipped') is None and c.attrib.get('status') not in {'pending','skipped','notrun'} for c in cases):return 'empty, incomplete, or fully skipped JUnit report'
            if any(c.find(tag) is not None for c in cases for tag in ('failure','error')):return 'JUnit contains failed test cases'
            if expected_scripts:
                reported={s.attrib.get('name') for s in doc.iter('testsuite') if int(s.attrib.get('tests',0))>0}
                if set(expected_scripts)-reported:return 'selected test scripts missing from JUnit report'
        except (OSError,ValueError,ET.ParseError):return 'missing or malformed JUnit report'
    return None
def execute(label,args,timeout,marker=None,xml=None,expected_scripts=None):
    started=time.monotonic(); timed_out=False
    process=subprocess.Popen(args,cwd=ROOT,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,start_new_session=True)
    try: output,_=process.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        timed_out=True;os.killpg(process.pid,signal.SIGKILL);output,_=process.communicate()
    except KeyboardInterrupt:
        os.killpg(process.pid,signal.SIGKILL);process.communicate();raise
    log=OUT/(label+'.log');log.write_text(output)
    reason='timeout' if timed_out else validate(output,process.returncode,marker,xml,expected_scripts)
    record={'name':label,'passed':reason is None,'reason':reason,'seconds':round(time.monotonic()-started,3),'log':str(log),'command':args}
    print(('PASS' if record['passed'] else 'FAIL')+f' {label} ({record["seconds"]:.2f}s)'+(' — '+reason if reason else ''),flush=True)
    if reason: print(ANSI.sub('',output)[-5000:],flush=True)
    return record

def run(groups,timeout=60,skip_import=False):
    OUT.mkdir(parents=True,exist_ok=True)
    legacy,selected=select(groups); godot=godot_path()
    base=[godot,'--headless','--path',str(ROOT),'--fixed-fps','60']
    records=[]
    if not skip_import:
        records.append(execute('import',[godot,'--headless','--path',str(ROOT),'--editor','--import','--quit'],max(timeout,120)))
        if not records[-1]['passed']: return finish(records,groups)
    xml=OUT/'gut.xml'
    if xml.exists():xml.unlink()
    command=base+['--script','addons/gut/gut_cmdln.gd','-gexit','-gdisable_colors',f'-gjunit_xml_file={xml}']
    files=gut_files(selected,groups)
    if selected is not None:
        command+=['-gconfig=','-gtest='+','.join('res://'+p.relative_to(ROOT).as_posix() for p in files)]
    expected=[p.relative_to(ROOT).as_posix() for p in files]
    records.append(execute('gut',command,timeout,marker='All tests passed!',xml=xml,expected_scripts=expected))
    for suite in legacy:
        records.append(execute(suite,base+['--script',f'res://tests/{suite}_smoke.gd'],timeout,marker='CHECKS COMPLETE; failures=0'))
    # Test the test runner itself: zero-exit engine errors and empty reports must fail closed.
    records.append(execute('runner', [sys.executable,'-m','unittest','discover','-s','tools','-p','test_*.py'],timeout))
    return finish(records,groups)
def finish(records,groups):
    passed=all(r['passed'] for r in records)
    report={'passed':passed,'selection':sorted(groups or {'all'}),'at':datetime.datetime.now().isoformat(),'results':records}
    (OUT/'report.json').write_text(json.dumps(report,indent=2,ensure_ascii=False)+'\n')
    root=ET.Element('testsuite',name='project',tests=str(len(records)),failures=str(sum(not r['passed'] for r in records)))
    for r in records:
        item=ET.SubElement(root,'testcase',name=r['name'],time=str(r['seconds']))
        if not r['passed']:ET.SubElement(item,'failure',message=r['reason']).text=r['log']
    ET.ElementTree(root).write(OUT/'report.xml',encoding='unicode',xml_declaration=True)
    print(f'{"PASS" if passed else "FAIL"}: {len(records)} stages. Report: {OUT/"report.json"}',flush=True)
    return 0 if passed else 1

def source_state():
    files=[]
    for folder in ['scripts','scenes','resources','assets','tests','tools','addons']:
        for p in (ROOT/folder).rglob('*'):
            if p.is_file() and p.suffix in {'.gd','.gdshader','.tscn','.tres','.png','.py','.json','.cfg'} and '__pycache__' not in p.parts:files.append(p)
    files += [ROOT/'project.godot',ROOT/'.gutconfig.json',ROOT/'dev',ROOT/'test']
    return {p.relative_to(ROOT).as_posix():(p.stat().st_mtime_ns,p.stat().st_size) for p in files}
def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--suite',action='append',choices=['all',*GROUPS,*ALL],default=[])
    parser.add_argument('--changed',nargs='+',default=[])
    parser.add_argument('--watch',action='store_true',help='Run initial full tests, then relevant tests after source changes.')
    parser.add_argument('--timeout',type=float,default=60)
    args=parser.parse_args()
    groups=set(args.suite)| (groups_for(args.changed) if args.changed else set())
    try:
        if args.timeout<=0:parser.error('timeout must be positive')
        if not args.watch:return run(groups,args.timeout)
        state=source_state()
        run(groups,args.timeout)
        print('Watching source files. Ctrl-C stops the watcher.',flush=True)
        while True:
            time.sleep(0.75); current=source_state()
            changed=[p for p in state.keys()|current.keys() if state.get(p)!=current.get(p)]
            if changed:
                time.sleep(0.35) # allow a short editor save burst to finish
                current=source_state();changed=[p for p in state.keys()|current.keys() if state.get(p)!=current.get(p)]
                state=current
                print('Changed: '+', '.join(changed),flush=True)
                run(groups_for(changed),args.timeout)
    except KeyboardInterrupt:return 130
    except (RuntimeError,ValueError,OSError) as exc:
        print(f'FAIL: {exc}',file=sys.stderr);return 2
if __name__=='__main__':sys.exit(main())
