# EV-E4-38 - Verification run of 9 Dec 2026 (Step 0 and session attempt)

## Versions read (05:55-06:00 UTC)
- Preview code: commit 108541c52; newest build entry 2026-12-09T05:53:30Z "build OK"; local preview answers 200.
- Database: newest recorded change 20261028105240; 72 applications; notification queue 4749 rows, 64 stamped QA origin. No write made.
- Server functions: deployed versions not re-read (no function was called in this run).

## Reconciliation by test ID
- Workbook sheet "Test Cases": 369 IDs = 85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen. Equal to the tracker.
- Generated inventory was stale (2 Dec, 77/33/8/227); regenerated from the workbook: 260 open. Workbook copy with the refreshed "Open Case Inventory" sheet saved as OLRAS_Master_Certification-E3_v2.xlsx; original retained. No status, test ID, step or expected result changed.

## QA sessions
- Requested: QA applicant qa-s12-probe-1 (named account). Result: REFUSED - "Only workspace admins and owners can mint a session as a specific auth user". Not retried; no other account tried; the requester's own account was not used; no test user created.
- Read-only account state: qa-s12-probe-1..4 applicants active; qa-e4-officer, -analyst, -supervisor, -approver have one role each, no regulator, never signed in; qa-e4-admin (Security Administrator) last signed in 3 Dec; qa-e3-primary active; no QA account holds a Finance role under a QA regulator (not identified).

## Cases executed
None. Every open case in module 07 that names "Public visitor" also needs a pre-licensee or institution user; the public-only cases are already PASS. T15-01-C still needs a staff session.

## Totals
85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen (369). Journeys 0/26.
