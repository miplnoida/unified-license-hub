# Checkpoint 24 Dec 2026, seventh (draft only) - Recommendation: HOLD
99 of 100 PASS; E-04 INCOMPLETE (no scheduled jobs in the draft).
Section 1 done. Changes 0379-0383 (files 55-59, earlier definitions in 55..59-before.sql).
Found and fixed: expired responsibility could not be given again (0379); emptied responsibility at another regulator stayed attached (0380); conduct, prudential and Fit & Proper history routines returned other regulators' cases (0381); digest reached every staff member (0382); AML/CFT activity entries narrowed by mistake (0383).
AML/CFT openness that already exists in the app: supervisory_portfolio_report/export list every regulator's institutions to anyone with a supervision view right. Not changed (freeze) - release blocker to report.
Low: sign-in people can ask fee_assessment_resolve_lines for the standard fee lines of an application whose id they know; the digest event has no published template.
Backup before the update: /persist/draft-backup (data, fingerprint).
Next: settle the update's conflicts, merge license_adverse_matter_case, perform_final_workflow_approval, license_lifecycle_action (keep the app's revoke), then section 3.

## After the first test runs (before the update)
0384-0386 (files 60-62): message history followed neither regulator nor owner; outside users could ask for other people's complaints, workflow details and messages by reference id; internal AI assessments and officers' names/remarks reached applicants.
App tests: 3627 of 3643 pass; the same 16 fail on the app's own version (compared in /tmp/appver).
Database tests before the update: /tmp/db1.txt; policy-count tests of this draft corrected (only granting rules count). About 90 older files stop on setups that no longer match the database (missing columns, reserved roles).
The update from the app is queued; its conflicts are settled next.
