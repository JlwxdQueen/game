"""Read and validate the Markdown backlog without modifying the project."""

import json
import re
from functools import lru_cache
from graphlib import CycleError, TopologicalSorter
from pathlib import Path

from run_tests import ALL, GROUPS

TASK_ID = r'[A-Z][A-Z0-9]*(?:-[A-Z0-9]+)*-\d+'
DEPENDENCY = re.compile(rf'(?:{TASK_ID}|O\d+)')
ROW = re.compile(rf'\|\s*\[({TASK_ID}) ([^\]]+)\]\(([^)]+)\)\s*\|\s*P(\d+)\s*\|'
                 r'\s*[^|]+\|\s*([^|]+?)\s*\|\s*([^|]*?)\s*\|')
STATUSES = {'Ready', 'In progress', 'Blocked', 'Done'}
META = re.compile(r'^\x60{3}json backlog\n(.*?)\n\x60{3}$', re.M | re.S)


def dependencies(text):
    plain = re.sub(r'\[([^\]]+)\]\([^)]+\)', r'\1', text).strip()
    ids = [] if plain in {'—', 'нет'} else [item.strip() for item in plain.split(',')]
    if len(set(ids)) != len(ids) or not all(DEPENDENCY.fullmatch(item) for item in ids):
        raise ValueError(f'invalid dependency list: {plain}')
    return ids


def index_tasks(text, issue):
    tasks = {}
    table = False
    for lineno, line in enumerate(text.splitlines(), 1):
        if line.startswith('| Задача |'):
            table = True
            continue
        if not line.startswith('|'):
            table = False
        if not table or re.fullmatch(r'[\s|:-]+', line):
            continue
        match = ROW.fullmatch(line)
        if not match:
            issue('invalid_row', 'INDEX.md', f'line {lineno}')
            continue
        key, title, path, priority, status, raw = match.groups()
        if key in tasks:
            issue('duplicate_id', key, f'INDEX.md line {lineno}')
            continue
        try:
            depends_on = dependencies(raw)
            if status not in STATUSES:
                raise ValueError(f'invalid status: {status}')
        except ValueError as exc:
            issue('invalid_row', key, str(exc))
            continue
        tasks[key] = dict(id=key, title=title, path=path, priority=int(priority), status=status, depends_on=depends_on)
    if not tasks:
        issue('empty_index', 'INDEX.md', 'no task rows')
    return tasks


def decision_registry(text, issue):
    decisions = {}
    section = ''
    for line in text.splitlines():
        if line.startswith('## '):
            section = line[3:].strip()
        match = re.match(r'\|\s*(O\d+)\s*\|\s*([^|]+?)\s*\|', line)
        if match:
            key, title = match.groups()
            status = {'Действующие решения': 'resolved', 'Требует решения разработчика': 'open'}.get(section, 'unknown')
            if key in decisions:
                issue('duplicate_decision', key, 'DECISIONS.md')
                decisions[key]['status'] = 'unknown'
            else:
                decisions[key] = dict(status=status, title=title)
    return decisions


def string_list(value):
    return (isinstance(value, list) and all(isinstance(item, str) and item for item in value)
            and len(value) == len(set(value)))


def card_metadata(text, key, issue):
    openings = re.findall(r'^\x60{3}json backlog[ \t]*$', text, re.M)
    if not openings:
        match = re.search(r'^P\d+ · \w+ · ([^·\n]+?) · Зависимости — (.*?)\.(?:\s|$)', text, re.M)
        if not match:
            raise ValueError('legacy status and dependencies not found')
        return {'status': match[1], 'depends_on': dependencies(match[2])}, 'legacy'
    blocks = META.findall(text)
    if len(openings) != 1 or len(blocks) != 1:
        raise ValueError('expected one complete json backlog block')
    data = json.loads(blocks[0])
    if not isinstance(data, dict) or set(data) != {'id', 'status', 'role', 'depends_on', 'paths', 'context', 'verification'}:
        raise ValueError('invalid metadata fields')
    if data['id'] != key:
        issue('id_mismatch', key, f'metadata id: {data["id"]}')
    if not isinstance(data['role'], str) or not re.fullmatch(r'[a-z]+(?:-[a-z]+)*', data['role']):
        raise ValueError('invalid metadata role')
    for section, fields in (('paths', {'primary', 'related', 'protected'}), ('verification', {'suites', 'references'})):
        if (not isinstance(data[section], dict) or set(data[section]) != fields
                or not all(string_list(items) for items in data[section].values())):
            raise ValueError(f'invalid {section} fields')
    if not string_list(data['context']) or not string_list(data['depends_on']):
        raise ValueError('invalid context or dependency list')
    return data, 'structured'


def check_path(root, value, read, *, reference):
    name, separator, anchor = value.partition('#')
    relative = Path(name)
    if (not name or relative.is_absolute() or '..' in relative.parts or re.search(r'[:\\*?\[\]\x00]', name)
            or (separator and (not reference or not anchor))):
        return False
    try:
        path = (root / relative).resolve()
        if not path.is_relative_to(root) or not path.exists():
            return False
    except (OSError, RuntimeError):
        return False
    if not separator:
        return True
    headings = re.findall(r'^#{1,6}\s+(.+)$', read(path) or '', re.M)
    return anchor in {re.sub(r'[^\w -]', '', heading.lower()).replace(' ', '-') for heading in headings}


def read_backlog(root):
    """Return indexed tasks, registry entries and validation errors for CLI consumers."""
    root = root.resolve()
    index = root / 'docs/backlog/INDEX.md'
    registry = root / 'DECISIONS.md'
    errors = []

    def issue(code, subject, detail):
        errors.append(dict(code=code, id=subject, detail=detail))

    @lru_cache(maxsize=None)
    def read(path):
        try:
            return path.read_text(encoding='utf-8')
        except (OSError, UnicodeError):
            return None

    index_text, registry_text = read(index), read(registry)
    for path, content in ((index, index_text), (registry, registry_text)):
        if content is None:
            issue('missing_file', path.name, str(path.relative_to(root)))
    tasks = index_tasks(index_text, issue) if index_text is not None else {}
    decisions = decision_registry(registry_text or '', issue)
    for key, task in tasks.items():
        try:
            card = (index.parent / task['path']).resolve()
        except (OSError, RuntimeError, ValueError):
            issue('invalid_path', key, task['path'])
            continue
        if not card.is_relative_to(root):
            issue('invalid_path', key, task['path'])
            continue
        task['path'] = card.relative_to(root).as_posix()
        text = read(card)
        if text is None:
            issue('missing_card', key, task['path'])
            continue
        if card.stem != key or not re.match(rf'^# {re.escape(key)}(?:\s|$)', text):
            issue('id_mismatch', key, task['path'])
        if not re.search(r'^\*\*Приёмка\.\*\*[ \t]*\S', text, re.M):
            issue('missing_acceptance', key, task['path'])
        try:
            data, kind = card_metadata(text, key, issue)
        except ValueError as exc:
            issue('invalid_metadata', key, str(exc))
            continue
        if data['status'] != task['status']:
            issue('status_mismatch', key, f'INDEX: {task["status"]}; card: {data["status"]}')
        if set(data['depends_on']) != set(task['depends_on']):
            issue('dependency_mismatch', key, f'INDEX: {task["depends_on"]}; card: {data["depends_on"]}')
        task['metadata'] = kind
        if kind == 'structured':
            for name in ('role', 'paths', 'context', 'verification'):
                task[name] = data[name]
            for paths in data['paths'].values():
                for path in paths:
                    if not check_path(root, path, read, reference=False):
                        issue('missing_path', key, path)
            for path in data['context'] + data['verification']['references']:
                if not check_path(root, path, read, reference=True):
                    issue('missing_path', key, path)
            for suite in data['verification']['suites']:
                if suite not in GROUPS and suite not in ALL and suite != 'all':
                    issue('unknown_suite', key, suite)

    graph = {}
    for key, task in tasks.items():
        graph[key] = [dep for dep in task['depends_on'] if dep in tasks]
        for dep in task['depends_on']:
            if dep not in tasks and dep not in decisions:
                issue('missing_dependency', key, dep)
        task['blocked_by'] = [dep for dep in task['depends_on']
                              if (tasks[dep]['status'] != 'Done' if dep in tasks
                                  else decisions.get(dep, {}).get('status') != 'resolved')]
        if task['blocked_by'] and task['status'] in {'Ready', 'Done'}:
            issue(task['status'].lower() + '_with_blockers', key, ', '.join(task['blocked_by']))
    try:
        order = list(TopologicalSorter(graph).static_order())
    except CycleError as exc:
        issue('cycle', 'INDEX.md', ' -> '.join(exc.args[1]))
        order = []
    for key in order:
        task = tasks[key]
        roots = {}
        for dep in task['blocked_by']:
            roots.update(dict.fromkeys(tasks.get(dep, {}).get('root_blockers') or [dep]))
        task['root_blockers'] = list(roots)
    return dict(tasks=tasks, decisions=decisions, errors=errors)


def backlog_result(root, args):
    if args not in (['check'], ['next'], ['blockers']):
        return {'ok': False, 'error': 'Usage: ./dev backlog check|next|blockers'}
    data = read_backlog(root)
    tasks, decisions, errors = data['tasks'], data['decisions'], data['errors']
    result = {'ok': not errors, 'errors': errors}
    action = args[0]
    if action == 'check':
        result.update(tasks=len(tasks), legacy=sum(t.get('metadata') == 'legacy' for t in tasks.values()))
    elif action == 'next':
        ready = sorted((t for t in tasks.values() if t['status'] == 'Ready'), key=lambda t: t['priority'])
        result['ready'] = [{k: t[k] for k in ('id', 'title', 'path', 'priority', 'metadata')} for t in ready] if not errors else []
    elif not errors:
        blocked = [{k: t[k] for k in ('id', 'path', 'metadata', 'blocked_by', 'root_blockers')}
                   for t in tasks.values() if t['status'] == 'Blocked']
        for task in blocked:
            if not task['blocked_by']:
                task['reason'] = 'declared_blocked'
        referenced = {dep for t in blocked for dep in t['blocked_by'] + t['root_blockers']}
        result.update(blocked=blocked, decisions={k: v for k, v in decisions.items() if k in referenced})
    else:
        result.update(blocked=[], decisions={})
    return result
