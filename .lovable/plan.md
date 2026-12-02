# Execution order: containment, S16 completion, functional fixes, readiness

This is an execution list for the uploaded instruction, not a new programme plan. The 369-case programme, the 268-case queue and every earlier safeguard stay as they are. The Primary User rollback is not executed and migration 0046 stays in place.

## What was checked just now (read-only)

- The direct route (`assign_primary_user`) and the portal-request approval (`entity_access_request_decide`) both hand over to one shared routine, `entity_primary_user_replace_internal`. None of the three contains any S16 hold today.
- No `authorization_control` table exists.
- The shared routine already works out the list of outgoing Primary Users before it changes anything.
- S16 statement, rollback and three test scripts exist under `.lovable/reviews/e4-b2`; S7 has a draft package (`s7-final.md`); the navigation-icon failure comes from one seeded menu row using `ChartNetwork`.

## Steps, in order

1. **Primary User containment (prepared for approval, not applied)**
   - One guard inside the shared routine, placed after the outgoing list is computed and before any record is changed: if the institution already has a different Primary User, refuse with `PRIMARY_USER_REPLACEMENT_SUSPENDED_PENDING_S16`.
   - Because both routes pass through this routine, one guard covers direct replacement and portal-request approval, and it applies to Super Administrators as well.
   - First-time assignment (no outgoing Primary User) keeps working. Secondary-user requests, reviews, rejections and withdrawals are untouched. An approval of a Primary User change fails as a whole, so the request stays "under review".
   - No switch that any signed-in account or backend function can flip: the hold is lifted only by a later approved database change after S16.
   - Deliverables: exact statement, exact rollback (current live text), and a cancelled-transaction test showing: replacement refused for officer, permission holder and Super Administrator on both routes with zero records changed; first-time assignment still succeeds; unrelated request types unaffected.
   - The pending Primary User request is not decided and the new permission is granted to nobody.

2. **Complete S16 (prepared and tested, not applied)**
   - Finish cancelled-transaction tests for the remaining 17 routines, 7 read rules, the licence-certificate file rule (add the date test), and officer / Super Administrator checks.
   - Review the eight routines still listed as "not yet reviewed line by line" only to confirm in or out; no wider review.
   - DEF-E4-24: correct `finalize_complaint_with_attachments` so the non-existent "staff" value is replaced by the existing authorised-staff test for that complaint (complainant, or internal staff with complaint authority in scope). No open attachment access. Authorization tests for complainant, in-scope officer, out-of-scope officer, unrelated institution user, signed-out caller.

3. **Functional fixes**
   - DEF-E3-46b: prepare the correspondence thread routine correction (inbound items carry their direction in delivery evidence) with rollback.
   - DEF-E3-49 and DEF-E3-67: keep as built; both stay queued for browser retest (the second needs a Conduct Analyst session).
   - Go through the defect register for other existing defects that are screen-only and need no sign-in to correct; fix those with rule tests. Status stays unchanged until seen in the browser.

4. **One consolidated approval package**
   - Replace `consolidated-approval-request.md` content for this round with independently approvable items: (a) containment, (b) S16 incl. certificate rule, (c) DEF-E4-24, (d) DEF-E3-46b, (e) S7. Each with exact statement, rollback, tests run and result, and what it holds back.

5. **Conduct Analyst**
   - Read-only report on the best existing QA account (current candidate: `qa-e4-analyst@qa.olras.invalid`): current roles, the permission still needed, regulator scope, maker-checker conflicts with the other QA accounts. Nothing assigned.

6. **QA sign-in**
   - Check whether the existing preview sign-in can open a named QA account without touching the genuine account, and record exactly what is still needed from the workspace administrator.
   - If any authorised QA session works, run that account's queued cases straight away (Partial first) and update workbook, tracker and defect register. No waiting for the other accounts.

7. **S7 and regression**
   - Complete the S7 package; not applied.
   - Navigation-icon failure: find the cause (seeded icon name outside the approved catalogue) and propose the correct fix (approved icon on that menu row, or catalogue addition if that is the approved route) without loosening the check. A data change goes into the approval package.
   - Run the full test suite, typecheck and build; run the database-backed checks where their prerequisites exist. No assertion removed or weakened; historical lint debt untouched.

8. **Report**
   - Actual work completed, functional defects fixed, approvals still required, QA sign-in status, functional cases executed, and the case totals (currently 77 PASS / 33 Partial / 8 Blocked / 227 Not tested / 24 Frozen).

## Not done in this round

No Primary User change, no request decision, no rollback of 0046, no S16 or S7 applied, no permission grants, no new or replacement QA accounts, no use of the genuine account, no emails, no publishing, no PASS without browser verification.

## Technical details

- Containment guard location: `entity_primary_user_replace_internal`, immediately after `v_outgoing` is filled and before `set_config('app.primary_user_replacement', ...)`:
  `IF cardinality(v_outgoing) > 0 THEN RAISE EXCEPTION 'PRIMARY_USER_REPLACEMENT_SUSPENDED_PENDING_S16' USING ERRCODE = '55000'; END IF;`
- `assign_primary_user` is adjusted only to return this refusal as its usual JSON error (`code: S16_NOT_READY`, http 409) instead of a raw exception; all permission, scope, conflict and eligibility checks stay ahead of it.
- This replaces the earlier singleton `s16_ready` control-row idea: a fixed guard has no activation path to protect, which is what "minimal" and "also covers Super Administrators" call for.
- Files: `.lovable/reviews/e4-b2/sql/v7/*.sql` + `.rollback.sql`, `tests/*.sql`, `s16-review.md`, `s7-final.md`, `consolidated-approval-request.md`, `functional-tracker.md`.
