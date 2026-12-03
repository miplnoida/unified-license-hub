# EV-E4-32 - 3 Dec 2026, 10:20-10:35 UTC

## 1. N3, N6, N5 (owner approval 10:20 UTC) - change 0062
Pre-apply reads
- Rights before: `_prudential_canonical_detect_run`, `resubmit_return`, `accept_review_suggestion` all executable by `authenticated` (plus owner, `service_role`, the sandbox read role and `app_certification_runner`); none by `anon`/PUBLIC.
- Callers: detection routine - `prudential_canonical_detect`, `tg_prudential_detect_on_acceptance` (both owner rights) and backend `prudential-monitoring-sweep` (backend credential). Resubmission routine - backend `resubmit-return` only. No screen calls either. `accept_review_suggestion` - screen hook `useCollabReview` (signed-in), so its execute right is kept.
- `review_narrative_fields` live rows = exactly the nine approved pairs.

Applied
- N3 / N6: execute revoked from PUBLIC, anon, authenticated; `service_role` kept.
- N5: one shared test `review_narrative_field_allowed(table, column)`; registry trigger `trg_review_narrative_fields_allowlist` (insert/update) and the same test inside `accept_review_suggestion` after the registry lookup. Routine otherwise unchanged (text before the change is in the pre-apply read and in git history of this file's sibling `sql/v10/`).

Read back
- `authenticated` execute: detection false, resubmission false, accept true (intended). `anon` false on all. `service_role` true on all. Trigger present and enabled.
- `app_certification_runner` and the sandbox read role still hold execute on these routines (not ordinary accounts; not changed, not in the approved text).

Signed-out direct calls (`signed-out-calls.txt`): detection 401 permission denied; resubmission 401 permission denied; accept 401 permission denied.

NOT verified: signed-in refusal of N3/N6; a filing acceptance still recording a detection run; a return resubmission through the screen; accepting a suggestion on screen; refusal of a tenth registry pair by a configuration manager. All need a QA session. Status: Fixed - Verification Pending.

Rollback: `sql/v10/rollback.sql` (never re-grants N3/N6 to ordinary accounts; N5 rollback drops only the registry trigger).

## 2. QA sessions
Named session for qa-e3-primary refused a third time: "Only workspace admins and owners can mint a session as a specific auth user". No test user created (no replacement accounts), requester's own account not used. Manual route given to the owner: sign in to the preview as the QA account and say which one is signed in.

## 3. Correspondence refresh (codebase note 8)
`correspondenceMutationKeys` now covers the list, feed, staff work queue, and for the open thread its conversation and case header / delivery evidence; every correspondence mutation uses it. Test `src/test/correspondenceRefresh.test.ts` (1). Screen check pending a session.

## 4. Web User deletion (DEF-E4-34)
Code path unchanged this round; its 11 failure-stage tests re-run and pass. Database part remains package v7 item 4 (not approved). No live deletion run.

## 5. Primary User integrity (read-only re-run)
- Active Primary links: 8; institutions with two or more active links: 0.
- Approved Primary memberships: 18; institutions with two or more: 1 (Apex, unchanged).
- Active links without an approved Primary membership: 2 (unchanged).
- Approved Primary memberships without an active link: 12 (EV-E4-29 recorded 13; 11 still belong to one account). The one-row difference was not traced.
- Nothing changed.

## 6. Scans
- Quick scan after 0062: complete; 1 Critical (the D1 structural flag on `classification_dependency_impact`, caller check already applied in 0058), 38 Warnings, 29 Info. The detection and resubmission routines are not reported.
- Deep scan started 10:24 UTC against the last saved code; result not in at the time of writing.

## 7. Local checks
Build OK (10:24:26Z entry). Code-quality baseline: no new violations (7,066 existing / 7,068 recorded). Targeted tests 12/12. Full regression not re-run this round. GitHub's own run: not confirmable from here.

## Not done
Workflow final approval, Institution 360, notification checks, QA configuration roles and QA-B1/QA-B2 data, DS-2 sign-in verification: all need a QA session. S7: not advanced (58 screen readers, 21 backend functions and 148 database routines still need the record-bound lookups, tests and rollback written). No certification case executed. Totals unchanged: 85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen.
