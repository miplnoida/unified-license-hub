#!/usr/bin/env python3
"""Validate explicitly approved row exports offline. Never connects to or modifies a database."""
import argparse
import json
import re
from pathlib import Path
from uuid import UUID

ALLOWED_TABLES = {'applications', 'licensees', 'licenses', 'entity_licenses', 'payments'}
IDENTIFIER = re.compile(r'^[a-z][a-z0-9_]*$')
TEST_MARKER = re.compile(r'@qa\.olras\.invalid|@qa\.invalid|\b(?:certification|simulated|demo)\b', re.I)

def validate(manifest):
    if not isinstance(manifest, dict) or manifest.get('version') != 1:
        raise ValueError('Expected a version 1 approved-record manifest.')
    if not isinstance(manifest.get('approval_reference'), str) or not manifest['approval_reference'].strip():
        raise ValueError('Record-level owner approval reference is required.')
    records = manifest.get('records')
    if not isinstance(records, list) or not records:
        raise ValueError('No approved records selected; nothing will be transferred.')
    keys, dependencies = set(), []
    for record in records:
        if record.get('approved') is not True:
            raise ValueError('Every selected record needs explicit approval.')
        table, row = record.get('table'), record.get('row')
        if table not in ALLOWED_TABLES or not isinstance(row, dict):
            raise ValueError('Table is outside this controlled licensing/payment transfer scope.')
        if any(not IDENTIFIER.fullmatch(column) for column in row):
            raise ValueError('Invalid column identifier.')
        UUID(str(row.get('id')))
        key = (table, row['id'])
        if key in keys:
            raise ValueError('Duplicate approved record.')
        keys.add(key)
        if TEST_MARKER.search(json.dumps(row)):
            raise ValueError('Test, QA or simulated data cannot be transferred.')
        refs = record.get('dependencies')
        if not isinstance(refs, list):
            raise ValueError('Every record needs an explicit dependency review, even when empty.')
        dependencies.append((key, refs))
    for source, refs in dependencies:
        for ref in refs:
            target = (ref.get('table'), ref.get('id'))
            if target in keys:
                continue
            # Accounts and master configuration must be commissioned/mapped separately.
            if ref.get('existing_target_verified') is not True or not ref.get('verification_reference'):
                raise ValueError(f'Unresolved dependency for {source[0]} {source[1]}.')
            UUID(str(ref.get('id')))
    return {'status': 'DRY_RUN_ONLY', 'approval_reference': manifest['approval_reference'],
            'record_count': len(keys), 'tables': sorted({t for t, _ in keys}),
            'required_next_checks': ['Verify all foreign keys against the target catalogue.',
                                     'Verify mapped account identities and regulator ownership.',
                                     'Rehearse governed imports with delivery and workers disabled.',
                                     'Compare row counts, record values and regulatory histories.',
                                     'Obtain final approval before any target write.']}

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('manifest', type=Path)
    parser.add_argument('--report', required=True, type=Path)
    args = parser.parse_args()
    report = validate(json.loads(args.manifest.read_text()))
    args.report.write_text(json.dumps(report, indent=2) + '\n')
    print(f"Approved-record dry run: {report['record_count']} selected; no database read or write.")

if __name__ == '__main__':
    main()