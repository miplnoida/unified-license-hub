#!/usr/bin/env python3
"""Compile already saved settings into an inert, reviewable candidate; never reads the live database.

Requires pglast. Original exports and migration history are untouched. Exclusions are explicit.
The result remains a candidate until installation and independent review pass.
"""
import hashlib
import json
import re
from collections import defaultdict
from pathlib import Path
from pglast import parse_sql

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'candidate'
SELECT = json.loads((ROOT / 'config/selection.json').read_text())
SECTORS = {k: v for k, v in SELECT['sectors'].items() if v != 'LEGACY'}
UUID = re.compile(r'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}')
TEST = re.compile(SELECT['test_name_pattern'])
OMIT = {'captcha_configurations', 'integration_alert_rules', 'app_environment_config'}

def scalar(node):
    if node.isnull:
        return None
    value = node.val
    for key in ('sval', 'ival', 'fval', 'boolval'):
        if hasattr(value, key):
            return getattr(value, key)
    raise ValueError(f'Unsupported SQL constant: {type(value).__name__}')

def literal(value):
    if value is None:
        return 'NULL'
    if isinstance(value, bool):
        return 'true' if value else 'false'
    if isinstance(value, int):
        return str(value)
    return "'" + str(value).replace("'", "''") + "'"

rows = {}
excluded = {}
groups = {}
index = {}
for file in sorted((ROOT / 'config').glob('*.sql')):
    group = file.stem.rsplit('-', 1)[0].upper()
    if group == 'LEGACY':
        continue
    for raw in parse_sql(file.read_text()):
        stmt = raw.stmt
        if type(stmt).__name__ != 'InsertStmt' or stmt.relation.schemaname != 'public':
            raise ValueError(f'Unexpected seed statement in {file.name}')
        table = stmt.relation.relname
        columns = [c.name for c in stmt.cols]
        for values in stmt.selectStmt.valuesLists:
            row = dict(zip(columns, map(scalar, values)))
            # Code alone is not a key in regulator/domain-specific vocabulary tables.
            key = (table, str(row.get('id', json.dumps(row, sort_keys=True))))
            if key in rows and rows[key] != row:
                raise ValueError(f'Conflicting seed row: {table} {key[1]}')
            rows[key] = row
            groups[key] = group
            if isinstance(row.get('id'), str) and UUID.fullmatch(row['id']):
                index[row['id']] = key

for key, row in rows.items():
    table = key[0]
    why = None
    if table in OMIT:
        why = 'environment-specific connection or recipient configuration requires commissioning'
    elif table == 'regulators':
        if row['code'] not in SELECT['regulators']:
            why = 'unconfirmed regulator'
        else:
            row['status'] = 'active' if row['code'] == SELECT['main_regulator'] else 'inactive'
            row['logo_url'] = None
    elif table == 'sectors' and row.get('name') not in SECTORS:
        why = 'sector not confirmed for initial production'
    if row.get('sector') in {k for k, v in SELECT['sectors'].items() if v == 'LEGACY'}:
        why = why or 'legacy sector name in configuration rather than a confirmed sector reference'
    for field in ('name', 'title', 'label', 'code', 'key', 'category', 'sector', 'sub_sector', 'description'):
        value = row.get(field)
        if isinstance(value, str) and value not in SELECT['not_test'] and TEST.search(value):
            why = why or f'test marker in {field}'
    if table in ('forms', 'form_templates', 'form_versions', 'registration_form_configs'):
        payload = json.dumps(row, ensure_ascii=False)
        if re.search(r'(?i)\bdemo(?:nstration)?\b|@qa\.olras\.invalid|\btest@gmail\.com\b', payload):
            why = why or 'test values inside form content'
    # Institution-specific monitoring fixtures and named recipients are not master configuration.
    for field, value in row.items():
        if value and field in ('entity_id', 'licensee_id', 'institution_id', 'recipient_user_ids', 'recipient_emails'):
            why = why or f'names development records or recipients in {field}'
        if isinstance(value, str) and re.search(r'"(?:licensee_ids|entity_ids|user_ids)"\s*:\s*\[\s*"', value):
            why = why or 'names development records inside configuration'
    if why:
        excluded[key] = why
    # Keep definitions, but do not commission any automatic delivery in the installer.
    if table == 'notification_event_configs':
        row['is_active'] = False
    if table == 'site_settings' and row.get('key') == 'application_settings':
        value = json.loads(row['value'])
        value.update(notification_channels=[], notify_on_form_version_change=False)
        row['value'] = json.dumps(value)
    if table == 'registration_form_configs':
        for field in row:
            value = row.get(field)
            if isinstance(value, str):
                row[field] = re.sub(r'https?://[^"\s]+', '', value)

changed = True
while changed:
    changed = False
    for key, row in rows.items():
        if key in excluded:
            continue
        for field, value in row.items():
            if field == 'id' or value is None:
                continue
            for uid in UUID.findall(str(value)):
                dependency = index.get(uid)
                if dependency in excluded:
                    excluded[key] = f'{field} depends on excluded {dependency[0]} {dependency[1]}'
                    changed = True
                    break
            if key in excluded:
                break

OUT.mkdir(exist_ok=True)
for folder in ('install', 'config', 'updates'):
    (OUT / folder).mkdir(exist_ok=True)
    for file in (OUT / folder).glob('*.sql'):
        file.unlink()
for file in sorted((ROOT / 'install').glob('0*.sql')):
    text = file.read_text()
    # These two obsolete fallbacks are superseded by the environment-setting migration below.
    text = text.replace("'https://sndfttzqmbkmkcnrvpfn.supabase.co/functions/v1/'", 'NULL::text')
    text = text.replace("'https://olras.mishainfotech.com'", 'NULL::text')
    (OUT / 'install' / file.name).write_text(text)

by_group = defaultdict(list)
counts = defaultdict(lambda: defaultdict(int))
for key, row in sorted(rows.items()):
    if key in excluded:
        continue
    table = key[0]
    columns = ', '.join('"' + c + '"' for c in row)
    values = ', '.join(map(literal, row.values()))
    # No conflict suppression: conflicting configuration must stop the installation.
    by_group[groups[key]].append(f'INSERT INTO public."{table}" ({columns}) VALUES ({values});')
    counts[groups[key]][table] += 1
for group, statements in by_group.items():
    # Parts of at most 1.5 MB keep every file reviewable; they load in name order.
    parts, size = [[]], 0
    for statement in statements:
        if size + len(statement) > 1_500_000 and parts[-1]:
            parts.append([])
            size = 0
        parts[-1].append(statement)
        size += len(statement)
    for number, part in enumerate(parts, 1):
        (OUT / 'config' / f'{group.lower()}-{number:02d}.sql').write_text('-- Inert candidate: generated from saved configuration only.\n' + '\n'.join(part) + '\n')

migrations = {int(m.name[:4]): m for m in (ROOT.parent / 'drizzle/migrations').glob('[0-9]*.sql')}
for number in range(418, max(migrations) + 1):
    if number not in migrations:
        raise ValueError(f'Missing release migration {number}')
# The release migrations are not copied into the candidate. The structure files were dumped from a
# database that already has every one of them applied, so replaying them here would duplicate work
# and trip their own definition guards. They stay in drizzle/migrations as the version-controlled
# record of how the structure came about.
(OUT / 'updates' / 'NOTES.txt').write_text(
    'The structure snapshot is followed by explicit forward corrections in install/07-*.sql.\n'
    'These contain 0428 through 0433; 0434 only stages development compatibility and is not installed.\n'
    'Production activation requires matching sign-in services; the candidate is not commissioned.\n'
    'No historical migration containing test or business records is blindly replayed.\n'
    'The migration files themselves remain in drizzle/migrations as the record of how the structure\n'
    'came about, and remain the way an older database is brought forward.\n'
)

(OUT / 'excluded.json').write_text(json.dumps([{'table': k[0], 'key': k[1], 'reason': v} for k, v in sorted(excluded.items())], indent=2))
(OUT / 'counts.json').write_text(json.dumps(counts, indent=2, sort_keys=True))
files = {str(p.relative_to(OUT)): hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(OUT.rglob('*.sql'))}
(OUT / 'manifest.json').write_text(json.dumps({'status': 'CANDIDATE_NOT_COMMISSIONED', 'main_regulator': 'FSRA', 'optional_packages': ['ACB', 'IBR', 'ABC_PRUDENTIAL', 'FSC_CONDUCT'], 'files': files}, indent=2))
print(json.dumps({'kept': sum(sum(c.values()) for c in counts.values()), 'excluded': len(excluded), 'groups': {k: sum(v.values()) for k, v in counts.items()}}, sort_keys=True))