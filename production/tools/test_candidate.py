"""Regression rules for the owner's production seed decisions; no database access."""
import hashlib
import json
import unittest
from functools import lru_cache
from pathlib import Path
from pglast import parse_sql

ROOT = Path(__file__).resolve().parents[1]
CANDIDATE = ROOT / 'candidate'

@lru_cache(maxsize=None)
def package_rows(package):
    result = {}
    files = sorted((CANDIDATE / 'config').glob(f'{package}-[0-9][0-9].sql'))
    assert files, f'No settings for {package}'
    for raw in (stmt for file in files for stmt in parse_sql(file.read_text())):
        stmt = raw.stmt
        table = stmt.relation.relname
        names = [c.name for c in stmt.cols]
        for values in stmt.selectStmt.valuesLists:
            row = {}
            for name, node in zip(names, values):
                row[name] = None if node.isnull else next(getattr(node.val, k) for k in ('sval', 'ival', 'fval', 'boolval') if hasattr(node.val, k))
            result.setdefault(table, []).append(row)
    return result

def seed_rows(package, table):
    return package_rows(package).get(table, [])

class ProductionSeedRules(unittest.TestCase):
    def test_only_fsra_is_activated(self):
        rows = [r for package in ('fsra', 'acb', 'ibr', 'abc_prudential', 'fsc_conduct') for r in seed_rows(package, 'regulators')]
        self.assertEqual({r['code'] for r in rows if r['status'] == 'active'}, {'FSRA'})
        self.assertEqual({r['code'] for r in rows if r['status'] == 'inactive'}, {'ACB', 'IBR', 'ABC_PRUDENTIAL', 'FSC_CONDUCT'})

    def test_initial_sectors_are_exactly_the_confirmed_fsra_sectors(self):
        selection = json.loads((ROOT / 'config/selection.json').read_text())
        expected = {k for k, v in selection['sectors'].items() if v == 'FSRA'}
        self.assertEqual({r['name'] for r in seed_rows('fsra', 'sectors')}, expected)
        self.assertFalse(list((CANDIDATE / 'config').glob('legacy*')))

    def test_no_named_development_recipients_or_connections(self):
        for package in ('base', 'fsra', 'acb', 'ibr', 'abc_prudential', 'fsc_conduct'):
            for table in ('captcha_configurations', 'integration_alert_rules', 'integration_connections', 'app_environment_config'):
                self.assertEqual(seed_rows(package, table), [])

    def test_notifications_stay_disabled_before_commissioning(self):
        events = seed_rows('base', 'notification_event_configs')
        self.assertTrue(events)
        self.assertTrue(all(r['is_active'] is False for r in events))
        settings = seed_rows('base', 'site_settings')
        app = next(json.loads(r['value']) for r in settings if r['key'] == 'application_settings')
        self.assertEqual(app['notification_channels'], [])
        self.assertFalse(app['notify_on_form_version_change'])

    def test_demo_form_and_legacy_dependencies_are_not_promoted(self):
        forms = seed_rows('fsra', 'forms')
        self.assertFalse(any(r['name'] == 'Applicant Verification' for r in forms))
        self.assertFalse(any(r.get('sector') == 'Building Society' for r in forms))

    def test_manifest_detects_changed_installation_files(self):
        manifest = json.loads((CANDIDATE / 'manifest.json').read_text())
        self.assertTrue(manifest['files'])
        for file, expected in manifest['files'].items():
            self.assertEqual(hashlib.sha256((CANDIDATE / file).read_bytes()).hexdigest(), expected, file)

    def test_registration_policy_links_require_production_commissioning(self):
        for row in seed_rows('base', 'registration_form_configs'):
            self.assertNotIn('https://olras.mishainfotech.com', json.dumps(row))
            self.assertNotIn('https://www.mishainfotech.com', json.dumps(row))

    def test_development_transition_settings_are_not_carried(self):
        for file in (CANDIDATE / 'updates').glob('*.sql'):
            self.assertNotRegex(file.read_text(), r'(?m)^UPDATE public\.app_environment_config', file.name)

if __name__ == '__main__':
    unittest.main()