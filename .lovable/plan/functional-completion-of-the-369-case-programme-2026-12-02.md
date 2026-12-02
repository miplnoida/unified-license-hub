# Functional completion of the 369-case programme

Functional certification leads from here (about 80% of effort); the remaining security work runs alongside it and gates only the cases that depend on it. Workbook, test IDs and acceptance criteria stay exactly as they are.

## Confirmed state today (read just now)

- Tracker baseline: 77 PASS / 33 Partial / 8 Blocked / 227 Not tested / 24 Frozen.
- The open-case inventory still shows the earlier 75 / 26 split; it is brought in line with the tracker before the first batch report.
- The four QA staff accounts (Officer, Supervisor, Analyst, Approver) still require a password change, so none of them can sign in.
- Only QA-B1 Regulator exists. QA-B2 Regulator has not been created.
- None of the five QA staff accounts has a regulator recorded on its profile.
- The Primary User replacement fix, the S16 corrections and S7 are prepared but not applied.

## Your actions (one list, nothing else needed from you)

1. Open `https://id-preview--62decc67-78ee-4fd3-a33b-2b8bfed1828c.lovable.app/admin/users` as Super Administrator.
2. For each account: row menu (three dots) → Reset password → enter a new password → Reset Password.
   - qa-e4-officer@qa.olras.invalid
   - qa-e4-supervisor@qa.olras.invalid
   - qa-e4-analyst@qa.olras.invalid
   - qa-e4-approver@qa.olras.invalid
3. `/admin/regulators` → Add regulator → Name **QA-B2 Regulator**, Code **QAB2**, Status **Active** → Save. Then the QA-B2 sector, sub-sector, category, form, fee and workflow exactly as in the QA-B2 sheet already in your Files (`OLRAS_E4_B1_QA-B2_Owner_Actions.md`, steps 2–6).
4. `/admin/operating-structure` → People & Responsibilities → for each person: Add responsibility → A sector → choose the QA sector.
   - QA-E4 Administrator: QA-B1 and QA-B2
   - QA-E4 Officer: QA-B1 only
   - QA-E4 Supervisor: QA-B2 only
   - QA-E4 Analyst: QA-B1 and QA-B2
   - QA-E4 Approver: QA-B1 and QA-B2
   - Renee Baptiste: none
5. Grant the new "assign Primary User" permission to the role you choose, once I report it is in place (needed only for the three Primary User handover cases).
6. Sign-in: when I ask, sign in on the preview sign-in page as the named QA account and set the permanent password on the change-password screen. Never send a password in chat.

Steps 1–2 unlock most signed-in cases. Steps 3–4 unlock the cross-regulator and two-regulator-institution cases. Nothing else is waiting on you.

## Cases held for the security changes

Only these wait; everything else proceeds.

- DEF-E4-21 and the new permission: T02-03-A, T02-03-B, T02-03-C (Primary user handover).
- S6 amendment: the Primary-User-change variant inside T02-02-A/B/C (Entity access request). The add, change-role and remove-secondary variants run now.
- S16: only the "ended, expired or not-yet-started access is refused" checks inside T02-04-B, T07 portal negatives and T09 filing negatives. Their other checks run now; a case stays Partial until its held check passes.
- S7: no case is held from execution, but a staff-visibility case is not PASS while current behaviour breaks its criteria; it is retested after S7.

This list is from the case titles; the first step confirms it line by line against each case's acceptance criteria and records it in the tracker.

## Execution order

Cases run as soon as their prerequisites exist, not batch by batch.

**Starts immediately, no owner action needed**
- Signed-out and public cases in module 07 (public register, service catalogue, public complaint intake and tracking) and the signed-out parts of module 02.
- Cases reachable with the QA Administrator session and the existing synthetic QA applicant.
- DEF-E4-23 browser check and positive checks of the security packages already applied.

**Batch A — Partial cases (33).** Each is reopened against its defect: fix where the change is inside the authorized boundary, retest in the app, confirm the saved data. Modules 04, 05, 06, 07, 08, 10, 12, 13, 14, 15, 16, 18, 19.

**Batch B — modules 01, 02 (staff roles and scope), 19.** Regulators, taxonomy, licence types, policy governance, Form Builder, Workflow Designer, fee and calendar configuration, roles and permissions, assignment and platform operations.

**Batch C — modules 02 (registration, access requests, secondary users), 03, 04, 05, 06, 07, 08.** Registration, Entity 360, new licence, Fit & Proper, licence lifecycle, licensee portal, fees and payments (database-only gateway; no real payment).

**Batch D — modules 09, 10, 12, 13, 14.** Returns, prudential supervision, planning, examinations, findings and corrective actions. Module 11 stays frozen.

**Batch E — module 15.** Complaints, conduct, investigations, enforcement, appeals.

**Batch F — modules 16, 17, 18.** Correspondence, notifications (mock provider only), documents, reports, dashboards, audit.

**Batch G — the 8 Blocked cases, defect retests and the 26 business journeys.** Document-scanning cases stay Blocked until the real scanner is available; no bypass.

## How each case is closed

- PASS only when the original acceptance criteria are met in the running app.
- Writes: the saved record is read back after reload and confirmed in the database.
- Approvals: full route with different people as maker and checker.
- A defect is reproduced, traced to its cause, fixed, retested in the app, covered by a regression test, and entered in the defect register and workbook. If the fix needs database or backend approval, the exact change and its undo are prepared and other cases continue.

## Security work in parallel (about 20%)

- Finish the S16 tests: all 26 routines, 8 read rules and the licence-certificate storage rule, including officer and Super Administrator paths.
- Build the dedicated Primary User permission and rewrite the direct replacement so the outgoing Primary User loses the institution's access unless independently authorized access remains, with no automatic Secondary or Authorised Representative conversion.
- Amend the access-request decision the same way, keeping reviewer-differs-from-decider, permission and all-regulators scope.
- Apply S16, the replacement fix and the S6 amendment together, only after the approved safety conditions pass, with the exact undo kept.
- Finish the S7 reader classification and final rule text; S7 is applied only on your separate approval.

## First steps on approval (owner instructions, 2 Dec 10:17 UTC)

1. Reconcile the workbook, tracker and open-case inventory to one set of totals, with every original test ID and acceptance criterion untouched.
2. Check in the browser whether the QA Administrator and the synthetic applicant sessions actually work; cases are assigned to them only after that check.
3. Start every available case straight away: the 33 Partial cases first, then the 227 Not tested, without waiting for your actions.
4. Hold only the single acceptance criterion a pending security change affects, never a whole module, and never run an operation through an authorization path already known to be unsafe.
5. Staff-visibility cases tied to S7 are not marked PASS while today's behaviour breaks their original criteria; they stay Partial or Fail with the defect noted.
6. Database and backend approval requests are collected into one consolidated request instead of interrupting execution.
7. Batches follow one another without waiting for your approval; after each one the workbook, tracker, defect register and evidence records are updated and the report is sent.

## Report after every batch

Case IDs executed · newly passed · still Partial or Blocked · defects found · defects fixed and retested · journeys completed · totals out of 369 · remaining owner actions · security progress.

## Safeguards unchanged

No routine real emails, no real payments, no publishing, no scheduler activation, no scanner bypass, no AML/CFT work, no changes to genuine records or accounts, no replacement QA accounts, no weakened tests or checks.

## Technical details

- Tracker: `.lovable/reviews/functional-tracker.md`; inventory: `.lovable/reviews/e4-b2/open-case-inventory.md`; workbook copy under `.lovable/reviews/workbook/`.
- Coordinated change set: `.lovable/reviews/e4-b2/sql/v5/` (S16 proposal and rollback), extended with the DEF-E4-21 command rewrite, the new permission row and the S6 decision-routine amendment.
- Browser runs use Playwright against the preview; database checks are read-only queries; negative authorization checks may use direct requests.
