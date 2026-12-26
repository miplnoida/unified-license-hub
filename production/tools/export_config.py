#!/usr/bin/env python3
"""Exports approved settings from the development database (reads only) into production/config.

  python3 production/tools/export_config.py [--check]

Every settings table is read, then a row is kept only if nothing it depends on is left out:
 * regulators and sectors are chosen by the owner's list in config/selection.json;
 * test, demonstration and certification rows are recognised by selection.json and by name;
 * people never travel: columns naming a user are emptied;
 * rows naming a left-out row (by key, by known id column or inside JSON) are left out with it.
Rows are then split into: base (no regulator), one file per regulator. Everything left out is
listed in config/left-out.csv with the reason.
"""
import csv, io, json, re, subprocess, sys
from collections import defaultdict
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]; CFG = ROOT / 'config'
sel = json.loads((CFG / 'selection.json').read_text())
csv.field_size_limit(10**9)
def q(sql):
    r = subprocess.run(['psql', '-X', '-q', '--csv', '-c', sql], capture_output=True, text=True)
    if r.returncode: raise SystemExit(sql[:200] + r.stderr[:500])
    return list(csv.DictReader(io.StringIO(r.stdout)))
UUID = re.compile(r'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}')
TABLES = [t for t in (CFG / 'tables.txt').read_text().split() if not t.startswith('#')]
tl = ','.join("'%s'" % t for t in TABLES)
cols = defaultdict(dict)
for r in q(f"select c.table_name t, c.column_name c, c.is_nullable n, c.is_generated g, c.column_default d, c.data_type y from information_schema.columns c where table_schema='public' and table_name in ({tl}) order by ordinal_position"): cols[r['t']][r['c']] = r
missing = [t for t in TABLES if t not in cols]
if missing: raise SystemExit('unknown tables ' + str(missing))
fks = q("""select c.conrelid::regclass::text t, a.attname c, n.nspname s, f.relname ft, fa.attname fc from pg_constraint c
  join pg_class f on f.oid=c.confrelid join pg_namespace n on n.oid=f.relnamespace join pg_attribute a on a.attrelid=c.conrelid and a.attnum=c.conkey[1]
  join pg_attribute fa on fa.attrelid=c.confrelid and fa.attnum=c.confkey[1] where c.contype='f' and array_length(c.conkey,1)=1""")
fk = defaultdict(dict)
for r in fks: fk[r['t'].replace('public.', '')][r['c']] = (r['s'], r['ft'], r['fc'])
GUESS = {'regulator_id': 'regulators', 'sector_id': 'sectors', 'sub_sector_id': 'sub_sectors', 'category_id': 'categories', 'service_id': 'services',
         'form_template_id': 'form_templates', 'template_id': None, 'role_id': None, 'workflow_id': 'approval_workflows', 'form_version_id': 'form_versions'}
USER = re.compile(r'(_by|_user_id|^user_id|_officer_id|_by_user|_by_id|_actor|^actor_id|owner_id)$')
data = {}
for t in TABLES:
    data[t] = [json.loads(r['j']) for r in q(f'select to_jsonb(x)::text j from public."{t}" x')]
key = {}
for t, rows in data.items():
    for c in ('id', 'key', 'code'):
        if c in cols[t]: key[t] = c; break
    else: key[t] = None
out = {}  # (t, i) -> reason
name_re = re.compile(sel['test_name_pattern'])
allow = set(sel['not_test'])
for t, rows in data.items():
    drop = sel['drop_where'].get(t)
    for i, r in enumerate(rows):
        if drop and eval(drop, {'__builtins__': {}, 'any': any, 'str': str, 're': re}, {'r': r}): out[t, i] = 'left out by selection.json'; continue
        if t in sel['names_not_checked']: continue
        for c in ('name', 'title', 'label', 'display_name', 'template_name', 'code', 'key', 'report_name', 'form_name', 'fee_name'):
            v = r.get(c)
            if isinstance(v, str) and v not in allow and name_re.search(v): out[t, i] = f'test or demonstration: {v}'; break
for i, r in enumerate(data['regulators']):
    if r['code'] not in sel['regulators']: out['regulators', i] = 'regulator not selected: ' + r['name']
for i, r in enumerate(data['sectors']):
    if r['name'] not in sel['sectors']: out['sectors', i] = 'sector not confirmed: ' + r['name']
index = {t: {str(r.get(key[t])): i for i, r in enumerate(rows)} for t, rows in data.items() if key[t]}
where = {}
for t, ix in index.items():
    for k, i in ix.items():
        if UUID.fullmatch(k): where.setdefault(k, (t, i))
def refs(t, r):
    for c, v in r.items():
        if v is None: continue
        f = fk[t].get(c)
        if f and f[0] == 'public' and f[1] in data and isinstance(v, str):
            j = index.get(f[1], {}).get(v) if f[2] == key[f[1]] else next((n for n, x in enumerate(data[f[1]]) if str(x.get(f[2])) == v), None)
            if (f[1], j) != (None, None): yield c, 'key', f[1], j
        elif isinstance(v, str) and UUID.fullmatch(v):
            if c != key[t] and v in where: yield c, 'id', *where[v]
        elif isinstance(v, (dict, list)) and f'{t}.{c}' not in sel['copies']:
            for u in set(UUID.findall(json.dumps(v))):
                if u in where: yield c, 'json', *where[u]
R = {(t, i): list(refs(t, r)) for t, rows in data.items() for i, r in enumerate(rows)}
soft = {tuple(x.split('.')) for x in sel['soft_columns']}
unresolved = defaultdict(int)
for t, rows in data.items():
    for i, r in enumerate(rows):
        for c, f in fk[t].items():
            v = r.get(c)
            if v is None: continue
            if f[0] != 'public' or f[1] not in data or USER.search(c):
                if f[1] in ('profiles', 'users') or USER.search(c) or cols[t][c]['n'] == 'YES': r[c] = None; unresolved[t, c, f[1]] += 1
                if cols[t][c]['n'] == 'NO': out.setdefault((t, i), f'needs {f[1]} ({c}), which is not a setting')
        for c in list(r):
            if c not in fk[t] and USER.search(c) and isinstance(r[c], str) and UUID.fullmatch(r[c]) and r[c] not in where:
                if cols[t][c]['n'] == 'YES': r[c] = None; unresolved[t, c, 'person'] += 1
                else: out.setdefault((t, i), f'names a person ({c})')
changed = True
while changed:
    changed = False
    for (t, i), rs in R.items():
        if (t, i) in out: continue
        for c, how, ft, fi in rs:
            if (ft, fi) in out and (t, c) not in soft:
                out[t, i] = f'{c} -> {ft}: {out[ft, fi]}'[:300]; changed = True; break
for (t, i), rs in R.items():
    if (t, i) in out: continue
    r = data[t][i]
    for c, how, ft, fi in rs:
        if (ft, fi) in out and (t, c) in soft:
            if how in ('key', 'id'): r[c] = None
            else:
                bad = {u for u in UUID.findall(json.dumps(r[c])) if where.get(u) in out}
                def scrub(v):
                    if isinstance(v, list): return [scrub(x) for x in v if not (UUID.findall(json.dumps(x)) and set(UUID.findall(json.dumps(x))) & bad)]
                    if isinstance(v, dict): return {k: scrub(x) for k, x in v.items() if not (isinstance(x, str) and x in bad) and k not in bad}
                    return v
                r[c] = scrub(r[c])
# ownership
code = {i: r['code'] for i, r in enumerate(data['regulators'])}
own = defaultdict(set); LEG = 'LEGACY'
for i, r in enumerate(data['regulators']): own['regulators', i] = {r['code']}
for i, r in enumerate(data['sectors']):
    if r['name'] in sel['sectors']: own['sectors', i] = {sel['sectors'][r['name']]}
fixed = set(own)
changed = True
while changed:
    changed = False
    for k, rs in R.items():
        if k in out or k in fixed: continue
        direct = [x for x in rs if x[0] == 'sector_id' and x[2] == 'sectors' and (x[2], x[3]) not in out]
        for c, how, ft, fi in (direct + [x for x in rs if x[2] == 'regulators'] if direct else rs):
            if (ft, fi) in out: continue
            new = own[ft, fi] - own[k]
            if new: own[k] |= new; changed = True
main = sel['main_regulator']; owner = {}; mixed = []
for k, o in own.items():
    if LEG in o and k not in fixed: o -= ({main} if o <= {LEG, main} and not any(x[0] == 'sector_id' and own[x[2], x[3]] == {main} for x in R.get(k, [])) else {LEG})
for t, rows in data.items():
    for i, r in enumerate(rows):
        if (t, i) in out: continue
        o = own[t, i]; extra = sorted(o - {main})
        if len(extra) > 1: out[t, i] = 'names several regulators: ' + ','.join(sorted(o)); mixed.append((t, i, o)); continue
        owner[t, i] = extra[0] if extra else (main if o else 'BASE')
# settings of retired sectors that confirmed settings still use travel with them
carried = []; also = set(); changed = True
while changed:
    changed = False
    for k, rs in R.items():
        if owner.get(k) in (None, LEG): continue
        for c, how, ft, fi in rs:
            if owner.get((ft, fi)) == LEG:
                owner[ft, fi] = main if owner[k] == 'BASE' else owner[k]; also.add((ft, fi)); changed = True; carried.append((ft, fi, k[0], c))
# a row may only name rows of its own file, the main regulator's file (for add-on regulators) or the base
bad = [(t, i, c, ft) for (t, i), rs in R.items() if (t, i) in owner for c, how, ft, fi in rs if (ft, fi) in owner and (ft, fi) not in soft
       and owner[ft, fi] not in ('BASE', owner[t, i]) and not (owner[t, i] not in ('BASE', main) and owner[ft, fi] == main) and not (owner[t, i] == LEG and (owner[ft, fi] == main or (ft, fi) in also)) and (t, c) not in soft]
order = sel.get('order') or TABLES
deps = defaultdict(set)
for t in TABLES:
    for c, f in fk[t].items():
        if f[1] in data and f[1] != t: deps[t].add(f[1])
done = []; left = list(TABLES)
while left:
    ready = [t for t in left if not (deps[t] - set(done))] or [min(left, key=lambda t: len(deps[t] - set(done)))]
    done += ready; left = [t for t in left if t not in ready]
def lit(v, y):
    if v is None: return 'NULL'
    if y in ('json', 'jsonb'): return "'" + json.dumps(v, ensure_ascii=False).replace("'", "''") + "'"
    if isinstance(v, bool): return 'true' if v else 'false'
    if isinstance(v, (int, float)): return repr(v)
    if y == 'ARRAY': return "'{" + ','.join('"' + str(x).replace('\\', '\\\\').replace('"', '\\"') + '"' if x is not None else 'NULL' for x in v).replace("'", "''") + "}'"
    s = json.dumps(v, ensure_ascii=False) if isinstance(v, (dict, list)) else str(v)
    return "'" + s.replace("'", "''") + "'"
over = sel['set_values']
files = defaultdict(list); counts = defaultdict(lambda: defaultdict(int))
for t in done:
    group = defaultdict(list)
    for i, r in enumerate(data[t]):
        for o in ([owner[t, i]] if (t, i) in owner else []) + ([LEG] if (t, i) in also else []): group[o].append({**r, **over.get(t, {})})
    cs = [c for c, m in cols[t].items() if m['g'] != 'ALWAYS']
    for o, rows in group.items():
        rows.sort(key=lambda r: json.dumps(r, sort_keys=True, default=str)); counts[o][t] = len(rows)
        for a in range(0, len(rows), 200):
            files[o].append(f'INSERT INTO public."{t}" (' + ', '.join(f'"{c}"' for c in cs) + ') VALUES\n' + ',\n'.join('(' + ', '.join(lit(r.get(c), cols[t][c]['y']) for c in cs) + ')' for r in rows[a:a + 200]) + '\nON CONFLICT DO NOTHING;')
with (CFG / 'left-out.csv').open('w', newline='') as f:
    w = csv.writer(f); w.writerow(['table', 'row', 'why'])
    for (t, i), why in sorted(out.items(), key=lambda x: (x[0][0], x[1])):
        r = data[t][i]; w.writerow([t, next((str(r[c]) for c in ('name', 'title', 'label', 'key', 'code', 'id') if r.get(c)), '')[:80], why])
print('rows', sum(map(len, data.values())), 'left out', len(out), 'mixed', [(t, sorted(o)) for t, i, o in mixed][:20])
from collections import Counter
nm = lambda t, i: next((str(data[t][i][c]) for c in ('name', 'title', 'label', 'key', 'code') if data[t][i].get(c)), '')
print('carried', Counter(t for t, *_ in carried), [(t, nm(t, i), f'{a}.{b}') for t, i, a, b in carried if t in ('sectors', 'approval_workflows', 'form_templates')])
(CFG / 'carried.txt').write_text('Retired-sector settings that confirmed settings still use:\n' + '\n'.join(sorted(f'{t}: {nm(t, i)} (used by {a}.{b})' for t, i, a, b in carried)) + '\n')
print('people cleared', sum(unresolved.values()))
print('cross references to fix', len(bad), sorted({(t, c, ft) for t, i, c, ft in bad})[:20])
print({o: sum(c.values()) for o, c in counts.items()})
if '--check' in sys.argv: sys.exit()
for old in CFG.glob('*.sql'): old.unlink()
for o, st in files.items():
    n, size, part = 1, 0, []
    for x in st + [None]:
        if x is None or (part and size + len(x) > 1_500_000):
            (CFG / f'{o.lower()}-{n:02d}.sql').write_text('-- Generated by production/tools/export_config.py. Settings only: no people, no records.\n' + '\n\n'.join(part) + '\n'); n += 1; size = 0; part = []
        if x: part.append(x); size += len(x)
(CFG / 'contents.json').write_text(json.dumps(counts, indent=1, sort_keys=True))
