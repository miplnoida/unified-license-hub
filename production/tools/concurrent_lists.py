#!/usr/bin/env python3
"""Repeatable SQL-only concurrent RLS list probe. No hosted Auth/HTTP certification.

Requires the local synthetic fixture prepared in an olras_rehearsal_ database. Never targets Cloud.
Evidence is written under /tmp; repeat count and sessions are deliberately bounded.
"""
import concurrent.futures
import json
import os
import statistics
import subprocess
import time
from pathlib import Path

if not os.environ.get('PGHOST', '').startswith('/tmp/') or not os.environ.get('PGDATABASE', '').startswith('olras_rehearsal_'):
    raise SystemExit('Refused: isolated local rehearsal database required.')

def query(sql):
    result = subprocess.run(['psql', '-X', '-At', '-v', 'ON_ERROR_STOP=1', '-c', sql], text=True, capture_output=True)
    if result.returncode:
        raise RuntimeError(result.stderr[-1000:])
    return result.stdout

users = query("SELECT id FROM public.rehearsal_fixture_ids WHERE kind='user' ORDER BY id").splitlines()
if len(users) != 5:
    raise SystemExit('Expected exactly five isolated fixture users.')

def probe(user):
    claims = json.dumps({'sub': user, 'role': 'authenticated', 'amr': [{'method': 'password'}]})
    sql = f"""BEGIN;
SET LOCAL statement_timeout='15s'; SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', '{claims}', true);
SELECT count(*), count(*) FILTER (WHERE applicant_id <> '{user}'::uuid) FROM public.applications;
SELECT id FROM public.applications ORDER BY created_at DESC,id DESC LIMIT 50;
ROLLBACK;"""
    started = time.perf_counter()
    output = query(sql).splitlines()
    population = next((s for s in output if s.count('|') == 1 and s.split('|')[0].isdigit()), None)
    if population != '800|0':
        raise RuntimeError(f'RLS population mismatch: {population}; expected 800 own rows, zero other-user rows')
    return round((time.perf_counter() - started) * 1000, 2)

rounds = []
for number in range(3):
    with concurrent.futures.ThreadPoolExecutor(max_workers=5) as pool:
        timings = list(pool.map(probe, users))
    rounds.append({'round': number + 1, 'sessions': 5, 'milliseconds': timings, 'max_ms': max(timings), 'mean_ms': statistics.mean(timings)})
result = {'scope': 'isolated SQL/RLS list calls only; not hosted sign-in or browser performance', 'institutions': 1000, 'applications': 4000, 'rounds': rounds, 'population_verified': '800 own / 0 other-user rows for every session'}
Path('/tmp/release-concurrent-lists.json').write_text(json.dumps(result, indent=2))
print(json.dumps(result, indent=2))