# QA access setup and functional verification run

## Starting point (read today)
- Totals: 85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen = 369. Open: 260. Journeys 0/26.
- Isolated test area exists: QA-B1 Regulator with its own sector, sub-sector, category, form, fee and two-step approval workflow.
- QA accounts found (all registered as QA, all on the undeliverable QA address domain):
  - Applicants: qa-s12-probe-1 to -4 (active, no staff role).
  - Staff, never signed in: qa-e4-officer (Licensing Officer), qa-e4-analyst (Licensing Analyst), qa-e4-supervisor (Licensing Supervisor), qa-e4-approver (Approver/Decision-Maker), qa-s12-employee-2 (QA-E4 Application Review Clerk).
  - qa-e4-admin (Security Administrator), last signed in 3 Dec.
- No role with a Finance name exists, and no QA account is identified as a Finance verifier.
- The last attempt to open a session as a named QA account was refused by the platform (workspace admin or owner only).

## Step 1 - QA access (done by me, recorded as I go)
1. Open a session as qa-e4-admin, then as each persona below. Your standing approval is the changed prerequisite, so the earlier refusal is retried once.
2. Personas, kept separate:

```text
Applicant         qa-s12-probe-1 (probe-2 for the draft-isolation second user)
Reviewer          qa-e4-officer
Approver          qa-e4-approver
Finance verifier  qa-s12-employee-2 (reused; currently unused)
QA administrator  qa-e4-admin
```

3. Through the OLRAS Roles and Users screens, signed in as the QA administrator: place reviewer, approver and Finance verifier under QA-B1 Regulator only, and give the Finance verifier the smallest role that carries payment verification. If no existing role fits, add a temporary role named "QA Finance Verifier (temporary)" holding only that permission, scoped to QA-B1.
4. Where a screen cannot make a QA-only change (for example the QA administrator's own authority is too narrow), I prepare the exact change and its undo, limited to QA account rows, save both under the review folder, and run it as one consolidated change.
5. A new synthetic QA account is created only if a persona still has no usable account; it is registered as QA on the undeliverable domain before any journey uses it.
6. QA credentials are reset through the existing staff reset (temporary password kept only for QA identities), never shown or stored.
7. Every change goes into a "QA access changes" list in the tracker with its removal step.

## Step 2 - Licensing journey (browser only, QA-B1 records only)
In this order, each with screenshots and record references:
1. Draft isolation: two drafts for one applicant and one for a second applicant; switching never mixes answers.
2. Form validation, including the three-year projections rule.
3. Review declaration: accepted once, remembered after sign-out, one forward button, asked again only after an answer changes.
4. Offline payment: one submission, duplicate entry refused, dialog closes, declaration unlocks submit, amounts shown in XCD.
5. Submission lock: no edit and no second submission after submit, on screen and by a direct refused call.
6. RFI: reviewer raises, applicant alone answers, lock reopens only for the requested items.
7. Final approval: reviewer and approver are different people; approval refused until Finance has verified the full amount.
8. Finance verification, then licence issuance and the licence record.

## Step 3 - The 260 open cases
- Batch A: 33 Partial and 7 Blocked. Then the 220 Not tested by module (batches B-G).
- A case is PASS only on real browser evidence; a screen that only renders is not a PASS. A blocked case records what it waits on and work moves on.
- Defects: reproduce in the browser, smallest fix, retest. Any database, backend-rule or security change is prepared with exact text and undo and requested once, consolidated.
- Tracker updated per batch; workbook updated every 10-15 executed cases as a new version, original kept.

## Step 4 - Close-down
- Remove every temporary grant, role and regulator placement added in Step 1; record the removal.
- Final totals reconciling to 369, journeys completed, defects fixed and retested, blockers.

## Limits that stay in force
- Only synthetic QA accounts and QA-B1 records are changed. No genuine FSRA, AML or STR record, Apex membership or Primary User arrangement is touched.
- QA email suppression stays on; no real email, no live charge, no publishing, no scheduler activation.
- Production permissions, role rules and security controls are unchanged; no test or check is weakened.
- PayPal stays parked. AML/CFT stays frozen (24 cases untouched).
- Your own account is never used.

## If the platform still refuses the named QA session
That is the one owner action: a workspace admin or owner must send the run request (or approve the QA sign-in card when it appears). I state it once and continue with everything that does not need a signed-in QA session.

## Technical details
- Session: the sandbox sign-in command for a named account, one persona per browser context, re-run each turn.
- Role assignment is authorised by `role_management.assign_role`; self-grants are refused by `trg_sec_user_roles_no_self_grant`, so grants are made by the QA administrator, never by the persona itself.
- Finance gate: `payment_submission_eligible` for submission; Finance verification of the full amount before licence issue.
- QA-origin of notifications is stamped from `qa_identity_registry`; any new account is added there first.
- Evidence under `.lovable/reviews/e4-b2/results/ev-e4-39+`; access log in `.lovable/reviews/functional-tracker.md`.
