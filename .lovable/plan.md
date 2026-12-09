# OLRAS functional verification run (batch plan)

Starting baseline (canonical tracker, confirmed today): 85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen = 369. Journeys 0/26. AML/CFT stays frozen and is not touched.

All standing safeguards apply: synthetic QA records only, normal browser journeys for every positive case, no real email, no publishing, no live charge, no scheduler activation, no replacement QA accounts, no use of the owner's own account, no unapproved database, backend or security change, Apex memberships and Primary User containment untouched, D2 / SEC-01 / Item E holds unchanged.

## Access blocker found while preparing this plan

Opening a session as a named QA account was refused again today: only a workspace admin or owner can authorise it, and this request was not sent by one. This is the same refusal recorded in the tracker since 2 Dec.

- Affected: every signed-in case, i.e. all of Step 2 and almost all of the 260 open cases.
- One owner action (either): a workspace admin or owner sends the "approved" message for this plan, or the requester signs in to the preview as the QA account the current step needs (this worked for qa-e4-admin on 2 Dec) and tells me which account is signed in.
- Until then only cases that need no sign-in (public register, signed-out refusals, public complaint intake and tracking pages) can be run.

## Step 0 - Confirm what is being tested

- Record the preview code version (latest commit), the newest build result, the latest applied database change, and the deployed version of each server function used by the licensing journey.
- Reconcile the open inventory by test ID between the tracker, `OLRAS_Master_Certification-E3.xlsx` and the generated inventory (the inventory file still shows the older 77/33/8/227 totals and will be regenerated). Any mismatch is listed by test ID before a case is run.

## Step 1 - QA sessions

Requested one at a time, in the order the journey needs them:

| Role in the journey | QA account | Known state (to be re-read first) |
|---|---|---|
| Applicant | one of qa-s12-probe-1..4 | active |
| Reviewer | qa-e4-officer / qa-e4-analyst | no regulator, temporary password, never signed in (as of 2 Dec) |
| Approver | qa-e4-approver (separate from reviewer) | same |
| Finance | account holding Finance verification for the QA regulator | to be identified read-only |
| Administrator checks | qa-e4-admin | worked before |

If a session is refused, or an account lacks the regulator placement or role its case needs, I report the exact role, the affected test IDs and the single owner action required, and continue with every case that does not depend on it. I do not assign regulators, reset passwords or change roles myself.

## Step 2 - One complete licensing journey ("Fixed - Verification Pending" first)

On a new synthetic application under the QA-B1 regulator:

1. Two separate drafts in different sectors; each keeps its own answers and reference after reload.
2. Mandatory-field errors name the form, section and field; the three-year projection table requires Years 1-3.
3. Review declaration is remembered; one forward button; re-asked only after an answer changes.
4. Offline payment: one submit, proof upload failure and retry, duplicate reference refused, accepted declaration unlocks Submit while Finance verification is still pending.
5. Submitted application is locked; opens for edit and response while an RFI is open; locks again on closure.
6. Staff reviewer reads every submitted answer and attachment.
7. Final approval with a separate approver: blocked while a gate (forms, Finance verification of the full amount, open RFI) is unmet, allowed once cleared; licence issued and visible after fresh sign-in.

Every write is confirmed after reload or a fresh sign-in. Evidence (screens, stored record read-back, role, QA record) is saved under `.lovable/reviews/e4-b2/results/ev-e4-38/`.

## Step 3 - Remaining cases

- Batch A: the 33 Partial and 7 Blocked cases.
- Then the 220 Not tested cases by module, in the existing batch order: B admin/config/roles/workflow, C registration/licensing/Fit & Proper/fees/portal, D returns/prudential/planning/examinations/findings, E complaints/enforcement, F correspondence/documents/reports, G journeys.
- This is more than one run can hold; each run completes as many batches as it can and reports where it stopped.

## Defect handling

- A defect is fixed only after it is reproduced in the browser, with the smallest safe change; the original case is then rerun and workflows sharing the code are checked.
- Screen and server-function fixes are made directly. A fix that needs a database, permission or security change is written up with exact statements and rollback and waits for owner approval; the case stays "Fixed - Verification Pending" or Blocked meanwhile.
- No test or CI rule is weakened; historical lint debt is left alone.

## PayPal (parked)

No work without owner approval. Reported as three separate milestones, each with its own status: QA simulation, real Sandbox capture with signed webhook, Live readiness. Online checkout stays unavailable.

## Records after every batch

- Tracker, workbook and regenerated inventory updated per test ID: role, QA record, evidence reference, status.
- PASS only when every acceptance criterion has real browser evidence in the intended role; automated or database-only proof never counts.
- Batch close: totals out of 369, journeys out of 26, each open blocker with its owner and next action.

## Technical details

- Sessions: the sandbox sign-in command for a named account (one approval per account), Playwright against the local preview at 1280x1800; one script folder per case group under `/tmp/browser`, evidence copied into the review folder.
- QA email suppression is verified read-only before the first write (`notification_event_queue.qa_origin`, `isQaEmail`) and re-read after each batch; queue counts recorded before and after.
- Read-back uses read-only queries only; application count (72 today) and the checksum of untouched genuine applications are recorded before and after each batch.
- Inventory regenerated with `.lovable/reviews/e4-b2/tools/build_inventory.py`; workbook saved as a new version, original retained.
- Carried into Step 2: the server-side missing-required check may still accept a projection table with fewer than three rows; if confirmed in the browser it is fixed in the server function, not only on screen.
