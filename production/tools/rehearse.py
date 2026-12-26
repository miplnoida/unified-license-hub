#!/usr/bin/env python3
"""Install a candidate on a NEW disposable local database only. Never targets Cloud.

PGHOST must be a local Unix socket; PGDATABASE must start olras_rehearsal_. Logs stay in /tmp.
The managed-platform stand-ins prove SQL installation, not hosted authentication or storage.
"""
import json
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
host = os.environ.get('PGHOST', '')
database = os.environ.get('PGDATABASE', '')
if not host.startswith('/tmp/') or not re.fullmatch(r'olras_rehearsal_[a-z0-9_]+', database):
    raise SystemExit('Refused: use a disposable olras_rehearsal_ database on a /tmp Unix socket.')
log = Path('/tmp') / f'{database}.log'
candidate = ROOT / 'candidate'
manifest = json.loads((candidate / 'manifest.json').read_text())
import hashlib
for file, expected in manifest['files'].items():
    if hashlib.sha256((candidate / file).read_bytes()).hexdigest() != expected:
        raise SystemExit(f'Candidate checksum mismatch: {file}')
subprocess.run(['createdb', database], check=True)
platform = (ROOT / 'tools/rehearsal_platform.sql').read_text()
# Cluster-wide roles were established once in the private rehearsal instance.
platform = re.sub(r'CREATE ROLE [^;]+;', '', platform)
optional = os.environ.get('OPTIONAL_PACKAGES', '').strip()
if not re.fullmatch(r'[a-z_, ]*', optional):
    raise SystemExit('Refused: OPTIONAL_PACKAGES holds package names separated by commas.')
pieces = ['BEGIN;', f"SET LOCAL olras.optional_packages = '{optional}';", platform]
pieces += [p.read_text() for p in sorted((candidate / 'install').glob('01-*.sql'))]
# Load configuration before adding triggers; afterwards every foreign key is validated normally.
packages = ['base', 'fsra'] + [p.strip().lower() for p in optional.split(',') if p.strip()]
for package in packages:
    files = sorted((candidate / 'config').glob(f'{package}-[0-9][0-9].sql'))
    if not files:
        raise SystemExit(f'Unknown package: {package}')
    pieces += [p.read_text() for p in files]
pieces += [p.read_text() for prefix in ('02-', '03-', '04-', '05-', '06-', '07-') for p in sorted((candidate / 'install').glob(prefix + '*.sql'))]
# The release migrations (0418 onwards) are not replayed: the structure files above were dumped
# from a database that already has every one of them applied, and replaying them would either
# duplicate work or trip their own "is this the old definition?" guards. Their files stay in
# drizzle/migrations as the record of how the structure came about.
pieces += ["""DO $validate$
DECLARE c record;
BEGIN
  FOR c IN SELECT conrelid::regclass AS relation, conname FROM pg_constraint
           WHERE connamespace = 'public'::regnamespace AND NOT convalidated LOOP
    EXECUTE format('ALTER TABLE %s VALIDATE CONSTRAINT %I', c.relation, c.conname);
  END LOOP;
END $validate$;"""]
pieces += [(ROOT / 'tools/verify_install.sql').read_text(), 'COMMIT;']
with log.open('w') as output:
    result = subprocess.run(['psql', '-X', '-v', 'ON_ERROR_STOP=1'], input='\n'.join(pieces), text=True, stdout=output, stderr=subprocess.STDOUT)
if result.returncode:
    lines = log.read_text().splitlines()
    print('\n'.join(lines[-14:]))
    raise SystemExit(result.returncode)
print(f'Empty SQL installation passed ({', '.join(packages)}): {database}; evidence {log}. Hosted integration remains unverified.')