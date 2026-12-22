# Modules 14–15: continue from the saved Module 14 point (120 minutes)

## Correction to the last report
The last report said seven Module 14 cases were demonstrated but listed six. The correct figure is six: T14-01-B, T14-02-A, T14-02-C, T14-03-A, T14-03-C, T14-04-A. None is recorded as PASS in the workbook yet; each is recorded only after the retest in step 1.

## Decisions applied
- Super Administrators no longer bypass the independence rules: they cannot issue or close a finding they raised, or verify or close a corrective action they requested or progressed. Their other administrative functions and regulator boundaries stay as they are.
- An institution's action plan counts as its initial response only. Closure still needs remediation evidence and verification by an independent officer.
- Existing enforcement, penalty and appeal policies are used as configured; no amounts, deadlines or appeal rules are invented.
- No real emails, no change to the app's data, no automatic accept, no publication. AML/CFT screens, configuration and records are not touched.

## Step 1 — Save and finish Module 14 (25 min)
1. Save all current changes to this draft's history.
2. Remove the Super Administrator exemption from the issue, close, verify and action-close rules (server and screen), with an undo file. Retest: author refused, involved officer refused, Super Administrator who raised the item refused, independent officer accepted.
3. T14-05-A/B/C: overdue monitoring and escalation on a second corrective action whose due date is set in the past at creation as a documented QA fixture date. Statuses change only through the normal commands. Check the overdue count, one escalation, a refused second escalation, and the notices.
4. T14-06-A/B/C: ineffective verification, reopening by an authorised officer, a repeat finding linked to the earlier one, a linked consequence (enforcement referral), and unchanged history on the closed records.
5. Check the Findings register and its open / overdue / escalated counts against the records.
6. Check Entity 360 counts signed in as the existing administrator who already has that access; the supervisor's permissions are not widened.
7. Record results for all 18 cases and save.

## Step 2 — Module 15 (70 min)
Reuse the existing three test institutions, licences, staff and examination; no new preparation.

| Journey | Cases |
|---|---|
| Complaint registration, staff read-back, refusals | T15-01-C |
| Information request, institution response, adjudication, redress | T15-03-A/B/C |
| Supervisory signal raised by the Conduct Analyst (DEF-E3-67 retest), investigation, evidence, linked finding | T15-04-A/B/C |
| Enforcement proceeding, institution representations | T15-06-C |
| Independent decision and appeal | T15-07-A/B/C |
| Sanction monitoring and publishable outcome | T15-08-A/C |

Each case is run on screen with the right account, read back after reload, and paired with its refusal checks (wrong role, other institution, out-of-scope officer, same-officer decision). A defect with no progress after 5–8 minutes is parked with its evidence and the run moves on. Results are saved after each journey.

## Step 3 — Regression and closure (25 min)
- Retest the Module 12–13 screens that share the changed finding and examination functions.
- Run the focused automated tests and confirm the build and type checks are clean.
- Compare this draft's recorded database changes with your app's latest saved version and renumber if needed, keeping other developers' changes intact.
- Complete the undo file for every database change.
- Update workbook v15, the functional tracker, the defect register and the consolidated 42-case report; save; give the merge-readiness verdict.

## Reporting rule
A case is PASS only when its full journey and refusals were shown on screen in this run. Anything else is reported as Partial, Blocked or Not tested with the reason. Target: 18/18 and 24/24.

## Technical details
- Independence rules live in `supervisory_finding_lifecycle`, `supervisory_remediation_validate` and `supervisory_remediation_transition`; the `is_super_admin` exemptions are removed in a new recorded migration (0253) with a matching undo script under `.lovable/reviews/m14-m15-2026-12-22/sql/`. Screen mirrors: `FindingClosurePanel.tsx`, `RemediationActionCard.tsx`.
- These finding routines are shared by every supervision domain, so the stricter rule also applies when an AML/CFT finding is issued or closed. No AML/CFT code, configuration, assessment or record is edited or exercised.
- `closureReadiness` in `useSupervisoryFinding.ts` keeps the institution plan as "response received" only; evidence and independent verification gates stay server-enforced.
- Overdue fixture: the action is created through `supervisory_remediation_open` and its `target_date` alone is back-dated by SQL in this draft's data, recorded in the report; no status column is written directly.
- Module 15 test accounts (`m1415-*@qa.olras.invalid`) get only the roles their journey needs, granted by the test Super Administrator; outbound email stays captured.
- Migration reconciliation follows the draft history repair procedure: main's journal entries byte-exact, draft entries appended and renumbered, `drizzle-kit check` clean.
