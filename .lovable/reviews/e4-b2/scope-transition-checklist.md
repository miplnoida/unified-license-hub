# Super Administrator checklist - QA scope setup (2 Dec 2026)

Sign in as a Super Administrator. Every step touches QA items only. Do not change any genuine account. Nothing here is done automatically.

Screen addresses and button names were read from the app source today. Field names inside the "A sector" / "Specific work" responsibility dialogs were not confirmed one by one; tell me if a step does not match the screen.

## A. Reset the QA staff accounts - `/admin/users`

For each account below: find the row -> row menu (three dots) -> **Reset password** -> enter a new password -> **Reset Password**. Expected: success message; the account shows "active". Enter each password into the preview sign-in form yourself when I ask; do not send passwords in chat.

| Account | Name | Current role (unchanged) |
|---|---|---|
| qa-e4-officer@qa.olras.invalid | QA-E4 Officer | Licensing Officer |
| qa-e4-supervisor@qa.olras.invalid | QA-E4 Supervisor | Licensing Supervisor |
| qa-e4-analyst@qa.olras.invalid | QA-E4 Analyst | Licensing Analyst |
| qa-e4-approver@qa.olras.invalid | QA-E4 Approver | Approver/Decision-Maker |

`qa-e4-admin@qa.olras.invalid` (QA-E4 Administrator, Security Administrator) already signs in; no reset needed.

## B. QA-B2 regulator and its configuration

Follow `.lovable/reviews/e4-b1/owner-actions-qa-b2.md` (also in Files as `OLRAS_E4_B1_QA-B2_Owner_Actions.md`) steps 1-6 unchanged: regulator **QA-B2 Regulator** (code **QAB2**) at `/admin/regulators`, then sector, sub-sector, category, form, fee and workflow, all named "QA-B2 ...". Today only **QA-B1 Regulator** exists. Expected after step 1: QA-B2 Regulator listed as Active.

## C. Regulator assignments for QA accounts - `/admin/operating-structure` -> People & Responsibilities

For each row: search the name in "Search staff" -> select the person -> **Add responsibility** -> **A sector** -> choose the regulator's QA sector -> save. Expected: the responsibility appears under "Responsibilities" as active.

| Account | Assign | Purpose |
|---|---|---|
| QA-E4 Administrator | QA-B1 **and** QA-B2 | covers the two-regulator institution; positive account, role and Primary User tests |
| QA-E4 Officer | QA-B1 only | negative: must be refused on the two-regulator institution; positive on a QA-B1-only institution |
| QA-E4 Supervisor | QA-B2 only | negative mirror of the Officer |
| QA-E4 Analyst | QA-B1 **and** QA-B2 | second officer for review/decision separation (reviewer must differ from decider) |
| QA-E4 Approver | QA-B1 **and** QA-B2 | decider for access requests and approvals |
| Renee Baptiste (qa-s12-employee-2) | none | negative: staff with no regulator must see and manage nothing |

Expected right after C: in `/admin/users`, signed in as QA-E4 Administrator, the QA accounts that share its regulators appear in the list (today it sees only itself). Genuine staff must not appear unless they hold only QA regulators.

## D. Two-regulator QA institution

1. Institution C (application under QA-B2, per the QA-B2 document) is approved through the normal screens once the QA accounts are reset. One settings row for the fit-and-proper gate is still awaiting your separate approval (noted in the QA-B2 document).
2. Second regulator: open the institution at `/admin/licensees/<id>` and add a licence/authorisation under **QA-B1 Regulator** so the institution resolves to both QA-B1 and QA-B2. I will confirm read-only that it resolves to exactly those two before any test.
3. Keep **QA-E3 Registration Applicant Ltd** as the single-regulator institution.

## E. Permissions (existing, no change requested)

- QA-E4 Administrator holds user management and role assignment through Security Administrator. It has no institution-management, finance or correspondence permission; cases needing those run under the Officer, Supervisor or Approver, or stay Blocked.
- No role definitions are changed. No Super Administrator authority is given to any QA account.

## F. What I do afterwards (no action from you)

Browser journeys: account creation by scope, role assignment, reset/status/edit, Primary User assignment, access request submit -> review -> decide with three different people, cross-regulator refusals, Security Events by regulator.
