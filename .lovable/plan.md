# Resume EV-E4-39 using the signed-in QA administrator tab

## What I confirmed just now (read-only)
- One preview tab is connected and I can read it: Supervisory Dashboard, signed in as "QA-E4 Administrator".
- I only read the page heading and account name. Nothing was clicked or changed.
- Totals are unchanged: 85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen (369). Journeys 0/26.

## How the session will be used
- Your tab stays the administrator. I operate it only for QA access setup, through the normal OLRAS screens (Employee Management, Roles, Manage Web Users).
- Each other persona runs in my own separate test browser, signed in with a QA password that the administrator screen issues. Your tab is never switched to another account.
- Please keep that tab open and signed in while setup runs. If it closes, setup pauses; tests already running in my browser continue.

## Step 1 - QA access setup (administrator tab)
1. Check which admin screens this account can open and act on.
2. Reset the password for each persona and keep it in a private temporary file, never shown in chat or in evidence:
   - Applicant: qa-s12-probe-1 (second applicant qa-s12-probe-2 for draft isolation)
   - Reviewer: qa-e4-officer
   - Approver: qa-e4-approver
   - Finance verifier: qa-s12-employee-2
3. Place reviewer, approver and Finance verifier under the QA-B1 regulator only, with the minimum role each needs. Finance uses the existing "QA Finance Verifier (temporary)" role if it carries the needed permission.
4. Complete the forced password change for each persona in my test browser.
5. Record every change with its removal step in EV-E4-39.

If the administrator account is not allowed to do one of these on screen, I stop that item, state the exact owner action once, and continue with whatever personas are ready.

## Step 2 - Licensing journey (my test browser, normal user steps only)
Order: applicant first, then reviewer, approver, Finance as access becomes ready.
1. Draft isolation between two applications and two applicants
2. Form validation, including the three-year projections
3. Review declaration remembered; single forward button
4. Offline payment: one submission, duplicate refused, declaration unlocks submit
5. Submission lock and duplicate-submission refusal
6. RFI raised by reviewer, answered by applicant, lock restored
7. Staff see the full submitted forms
8. Final approval gates, Finance verification, licence issuance

Existing record 1B41149E and its payments are not touched; the journey uses a new QA application.

## Step 3 - Open cases
Batch A (33 Partial + 7 Blocked), then the 220 Not tested in module batches B-G, as far as the ready personas allow.

## Step 4 - Records and cleanup
- Tracker and workbook updated only for cases actually run in the browser, each with its evidence reference.
- Defects: reproduce in the browser, smallest fix, re-verify. Any database or security change is put to you first with its rollback.
- At the end: remove temporary role grants and regulator placements, record final totals.

## Limits that stay in force
QA email suppression on, no real emails, no live charges, no publishing, PayPal parked, AML/CFT frozen, Apex memberships and Primary User containment untouched, no genuine account or business record changed, no test data created through API calls.

## Technical details
- Administrator tab is driven with short page actions (each limited to 5 seconds), so setup is done in small steps and re-read after each.
- Read-only database checks confirm each role and placement change after it is made on screen.
- Evidence: `.lovable/reviews/e4-b2/results/ev-e4-39/` (continued), tracker `.lovable/reviews/functional-tracker.md`, workbook saved as a new version with the original kept.
