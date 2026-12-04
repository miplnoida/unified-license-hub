# Functional completion: Sessions 1 and 2 (modules 01-08, 16, 17, 19)

## Starting point (read today)

- Master tracker: `OLRAS_Master_Certification-E3.xlsx` in Files (19 modules, 123 features, 369 cases, 26 journeys, 24 known gaps), confirmed by the owner.
- Opening counts in that workbook: 85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen.
- Open cases in the prioritised modules: 155.

| Module | PASS | Partial | Blocked | Not tested |
|---|---|---|---|---|
| 01 Configuration | 4 | 0 | 0 | 14 |
| 02 Identity and access | 5 | 2 | 0 | 11 |
| 03 Registration, Entity 360 | 3 | 1 | 0 | 14 |
| 04 Applications | 9 | 1 | 0 | 11 |
| 05 Fit and Proper | 5 | 2 | 1 | 10 |
| 06 Licensing lifecycle | 7 | 4 | 0 | 13 |
| 07 Portal, public register | 8 | 5 | 0 | 8 |
| 08 Fees and payments | 0 | 3 | 0 | 12 |
| 16 | 5 | 0 | 0 | 13 |
| 17 | 2 | 0 | 2 | 11 |
| 19 | 7 | 1 | 0 | 16 |

- Signed-in browser verification is done by the owner's QA analyst from module-wise retest sheets. Implementation and automated verification do not wait for a QA session.

## How the work runs

General security remediation and scans stop. Existing controls and open findings stay as they are; only a serious security defect inside a journey being worked is fixed.

Each batch follows the same loop, with no separate assessment report:

1. Read every open case in the batch against the current screens, server rules and stored data.
2. Fix confirmed defects straight away, with a targeted automated test for each rule changed.
3. Run the journey in the browser where a QA session is open (buttons, validations, search, filters, exports, downloads), then read the stored records back (relationships, status changes, applicant and regulator views in step).
4. Where no session is open, mark the case "Fixed - Verification Pending" or "Ready for QA" and add it to the QA retest sheet. Never PASS without a browser run.
5. Update the tracker and the workbook with the same test, feature, journey and gap IDs, evidence ID and commit reference.

A blocked case does not stop the batch; it is recorded with its dependency and the next case starts.

## Batches

All 155 open cases are covered. Independent batches run in parallel; within each, Partial and Blocked cases that unlock other journeys go first. Each module's QA retest sheet is issued as soon as that module is ready.

1. **Licensing spine (04, 06, 08, part of 03)**: registration approval, New Application as independent drafts, dynamic forms and uploads, fee and simulated payment, invoice and receipt, submission, RFI, correction, resubmission, review with maker-checker, final approval, licence issue. Includes the browser proof still owed for DEF-E4-68 to 75 and 81 to 84.
2. **Platform configuration (01, 19 configuration part)**: regulators, sectors, categories, licence types, master data, Form Builder (field types, rules, versions, publication on QA forms only), Workflow Designer, fee and calendar setup, notification templates, settings, configuration history.
3. **Users and access (02, 19 audit part)**: employees, Web Users, roles, permissions and scopes checked as ordinary roles, entity access requests, audit trail entries. Primary User replacement stays held.
4. **Institution records (03, 05)**: Entity 360, Person 360, ownership and beneficial owners, Fit and Proper assessments.
5. **After the licence (06, 07)**: Primary User and institution portal access, post-licence requests, renewal, amendment, suspension, surrender, expiry, public register.
6. **Connected services (16, 17)**: correspondence, notifications (queue and in-app only, no real email), documents and connected reports as the workbook defines these two modules.
7. **Consolidated regression** once, after batches 1 to 6: full automated suite, typecheck, build, lint baseline.
8. Remaining modules (09, 10, 12 to 15, 18) continue afterwards; module 11 stays Frozen.

## What stays with the owner

- The QA analyst runs the retest sheets and returns results; cases move to PASS only on that evidence.
- QA officer, analyst, supervisor and approver accounts still have no regulator cover or usable password; ordinary-role and maker-checker cases are listed as blockers with exact owner steps, not skipped silently.

## Report after each batch

Opening and closing counts, module-wise progress, exact test IDs moved, defects fixed with commit references, journeys completed, blockers needing you, and QA retest steps.

## Safeguards kept

No real emails, real payments, publishing or scheduler activation. No change to genuine business records, Apex memberships, Primary User containment, regulator assignments, or the AML/CFT freeze. D2, SEC-01, bulk intake and Item E stay held. Database changes that touch access rules are shared with exact statement and undo before they are applied.

## Technical details

- Master sources: `.lovable/reviews/functional-tracker.md`, `.lovable/reviews/e4-b2/open-case-inventory.md`, workbook sheets Test Cases, Features, Journeys, Known Gaps, New Defects, Evidence.
- Workbook edits are made on a copy under `/tmp`, checked, then saved back to Files under the same name; IDs, steps and expected results are never altered.
- Browser runs use Playwright against the preview with the session the owner opens; read-back uses read-only queries.
- Fixes stay within the journey: screen code, edge functions, and migrations only where a confirmed defect requires one.
- Pending browser proofs carried in: DEF-E4-57, 59, 68 to 75, 81 to 84, plus 0064/0065 Primary User rules.
