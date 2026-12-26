#!/usr/bin/env python3
"""Compare the structure of the release database with a rehearsed installation. Reads catalogues only.

Reference: the PG* environment of the release database. Installation: REHEARSAL_HOST, REHEARSAL_PORT,
REHEARSAL_USER and REHEARSAL_DB on a private /tmp socket. Exits non-zero on any unexplained difference.
"""
import json
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
# Certification tooling and the test extension's own views never go to production (install/left-out.txt).
LEFT_OUT = re.compile(r'\b(cert_|rc1_|certification_seed_manifest|pg_all_foreign_keys|tap_funky|a2_detection_reset_nonproduction|sandbox_exec)')
ROLES = "('anon','authenticated','service_role')"
QUERIES = {
    'tables': "SELECT c.relname, c.relkind::text||' rls='||c.relrowsecurity FROM pg_class c WHERE c.relnamespace='public'::regnamespace AND c.relkind IN ('r','p','v','m')",
    'columns': "SELECT c.relname||'.'||a.attname, format_type(a.atttypid,a.atttypmod)||' notnull='||a.attnotnull||' default='||COALESCE(pg_get_expr(d.adbin,d.adrelid),'') FROM pg_attribute a JOIN pg_class c ON c.oid=a.attrelid LEFT JOIN pg_attrdef d ON d.adrelid=c.oid AND d.adnum=a.attnum WHERE c.relnamespace='public'::regnamespace AND c.relkind IN ('r','p') AND a.attnum>0 AND NOT a.attisdropped",
    'views': "SELECT c.relname, md5(pg_get_viewdef(c.oid))||' '||COALESCE(c.reloptions::text,'') FROM pg_class c WHERE c.relnamespace='public'::regnamespace AND c.relkind IN ('v','m')",
    'functions': "SELECT p.proname||'('||pg_get_function_identity_arguments(p.oid)||')', md5(pg_get_functiondef(p.oid)) FROM pg_proc p WHERE p.pronamespace='public'::regnamespace AND p.prokind IN ('f','p') AND NOT EXISTS (SELECT 1 FROM pg_depend x WHERE x.objid=p.oid AND x.deptype='e')",
    'constraints': "SELECT conrelid::regclass::text||'.'||conname, pg_get_constraintdef(oid) FROM pg_constraint WHERE connamespace='public'::regnamespace AND contype<>'n'",
    'indexes': "SELECT indexname, indexdef FROM pg_indexes WHERE schemaname='public'",
    'triggers': "SELECT t.tgrelid::regclass::text||'.'||t.tgname, pg_get_triggerdef(t.oid)||' '||t.tgenabled::text FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid WHERE c.relnamespace='public'::regnamespace AND NOT t.tgisinternal",
    'policies': "SELECT tablename||'.'||policyname, permissive||cmd||roles::text||COALESCE(qual,'')||'/'||COALESCE(with_check,'') FROM pg_policies WHERE schemaname='public'",
    'table_rights': f"SELECT c.relname||':'||r.rolname||':'||v.p, has_table_privilege(r.rolname,c.oid,v.p)::text FROM pg_class c CROSS JOIN pg_roles r CROSS JOIN (VALUES ('SELECT'),('INSERT'),('UPDATE'),('DELETE'),('TRUNCATE')) v(p) WHERE c.relnamespace='public'::regnamespace AND c.relkind IN ('r','p','v','m') AND r.rolname IN {ROLES}",
    'function_rights': f"SELECT p.proname||'('||pg_get_function_identity_arguments(p.oid)||'):'||r.rolname, has_function_privilege(r.rolname,p.oid,'EXECUTE')::text FROM pg_proc p CROSS JOIN pg_roles r WHERE p.pronamespace='public'::regnamespace AND r.rolname IN {ROLES} AND NOT EXISTS (SELECT 1 FROM pg_depend x WHERE x.objid=p.oid AND x.deptype='e')",
}

def read(sql, env):
    out = subprocess.run(['psql', '-X', '-q', '-At', '-v', 'ON_ERROR_STOP=1', '-c',
                          'SET search_path = pg_catalog;', '-c', f'SELECT json_agg(json_build_array(k, v)) FROM ({sql}) q(k, v)'],
                         env=env, text=True, capture_output=True)
    if out.returncode:
        raise SystemExit(out.stderr.strip())
    return {k: re.sub(r'\s+', ' ', v or '') for k, v in (json.loads(out.stdout) or [])}

private = {k: v for k, v in os.environ.items() if not k.startswith('PG')}
private.update(PGHOST=os.environ['REHEARSAL_HOST'], PGPORT=os.environ['REHEARSAL_PORT'], PGUSER=os.environ['REHEARSAL_USER'], PGDATABASE=os.environ['REHEARSAL_DB'])
if not private['PGHOST'].startswith('/tmp/'):
    raise SystemExit('Refused: the installation must be a private rehearsal database.')
expected = json.loads((ROOT / 'tools/schema_differences_accepted.json').read_text())
report, unexplained = {}, 0
for kind, sql in QUERIES.items():
    release, installed = read(sql, dict(os.environ)), read(sql, private)
    rows = {'missing': sorted(set(release) - set(installed)), 'extra': sorted(set(installed) - set(release)),
            'different': sorted(k for k in set(release) & set(installed) if release[k] != installed[k])}
    accepted = expected.get(kind, {})
    rows = {name: [k for k in keys if not LEFT_OUT.search(k) and k not in accepted] for name, keys in rows.items()}
    unexplained += sum(map(len, rows.values()))
    report[kind] = {'release': len(release), 'installed': len(installed), 'accepted': len(accepted), **rows}
(ROOT / 'evidence').mkdir(exist_ok=True)
(ROOT / 'evidence/schema-comparison.json').write_text(json.dumps(report, indent=1))
for kind, row in report.items():
    print(f"{kind:16} release {row['release']:5} installed {row['installed']:5} missing {len(row['missing']):4} extra {len(row['extra']):4} different {len(row['different']):4}")
print('Unexplained differences:', unexplained)
sys.exit(1 if unexplained else 0)
