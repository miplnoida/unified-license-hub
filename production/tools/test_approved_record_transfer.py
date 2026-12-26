import copy
import unittest
from approved_record_transfer import validate

class ApprovedTransferRules(unittest.TestCase):
    def manifest(self):
        return {'version': 1, 'approval_reference': 'Owner record selection', 'records': [
            {'table': 'applications', 'approved': True, 'row': {'id': '00000000-0000-4000-8000-000000000001', 'application_number': 'APP-2026-002033'}, 'dependencies': []}]}

    def test_explicit_selection_is_dry_run_only(self):
        self.assertEqual(validate(self.manifest())['status'], 'DRY_RUN_ONLY')

    def test_unapproved_record_is_refused(self):
        value = self.manifest(); value['records'][0]['approved'] = False
        with self.assertRaises(ValueError): validate(value)

    def test_qa_and_simulated_records_are_refused(self):
        for marker in ('simulated', 'qa@qa.olras.invalid', 'Certification Institution'):
            value = self.manifest(); value['records'][0]['row']['note'] = marker
            with self.assertRaises(ValueError): validate(value)

    def test_accounts_are_not_transferred(self):
        value = self.manifest(); value['records'][0]['table'] = 'auth.users'
        with self.assertRaises(ValueError): validate(value)

    def test_unresolved_dependency_is_refused(self):
        value = self.manifest(); value['records'][0]['dependencies'] = [{'table': 'profiles', 'id': '00000000-0000-4000-8000-000000000002'}]
        with self.assertRaises(ValueError): validate(value)

    def test_duplicates_are_refused(self):
        value = self.manifest(); value['records'].append(copy.deepcopy(value['records'][0]))
        with self.assertRaises(ValueError): validate(value)

if __name__ == '__main__': unittest.main()