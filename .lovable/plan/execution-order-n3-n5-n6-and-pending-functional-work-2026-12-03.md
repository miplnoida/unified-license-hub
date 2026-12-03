# Execution order: N3, N5, N6 and pending functional work

Approving this switches the project to build mode and starts the work below in this order. It is the execution list for what you authorised, not a new assessment. N1, package v7 items 3 to 7, DS-2 stage 4 and S7 database changes stay unapplied.

## 1. Approved database restrictions (N3, N6, N5)

For each: re-read current callers and rights first, apply, read rights back, test signed-out refusal, then signed-in refusal once a QA session exists. Status stays "Fixed — Verification Pending" until the signed-in and screen checks pass.

- N3 (DEF-E4-51): close the prudential detection routine to ordinary accounts; internal callers and the backend sweep keep access.
- N6 (DEF-E4-54): close direct calls to the return resubmission routine; the already-deployed backend function remains the only caller.
- N5 (DEF-E4-53): limit "accept suggestion" to the nine existing review fields, both when the field list is edited and inside the routine itself.
- Rollback for N3 and N6 never re-opens them to ordinary accounts. Rollback for N5 removes only the edit guard; the in-routine check stays. The previous routine text is saved before any change.

## 2. QA sessions

- Try to open sessions for qa-e3-primary, qa-s12-probe-1 and qa-e4-admin.
- If refused again, give you the exact manual sign-in steps and continue with everything that needs no session.
- No replacement accounts, no genuine account, no emailed credentials.

## 3. Functional fixes

- Correspondence: one shared refresh so a reply or dispatch updates the conversation, case header, delivery panel and staff queue together.
- Web User deletion: finish the recoverable, repeat-safe flow and its failure-stage tests; no live deletion of a genuine account.
- Workflow final approval, Institution 360, notifications: reproduce each in the browser with a QA session, fix what the screen shows, re-check on screen. Where no session is available, fix only what code and data reads confirm and mark it unverified.

## 4. QA setup, S7 and Primary User

- QA setup (already approved): temporary minimum QA-only configuration roles, QA-B1/QA-B2 services, forms, return configuration, open periods and fee records, through the normal screens; temporary roles removed afterwards. No regulator assignment for existing staff.
- S7: write the final statement, screen changes, tests and rollback for the 58 classified profile readers. Code-only parts are applied; database parts go into one approval package.
- Primary User integrity: read-only re-run of the one-active-Primary and containment checks; findings reported, nothing changed.

## 5. Security scan reconciliation

- Run the quick scan and a deep scan after section 1 lands, against current saved code.
- Reconcile every Critical item against DEF-E4-39 to 55 and DS-1 to DS-7: reported / no longer reported / stale wording.
- Fix remaining Criticals that are code-only; put database ones in the approval package.

## 6. Certification

- Continue the 369-case programme with browser evidence wherever a session and data exist; update the tracker and evidence folder.
- Nothing marked PASS without a browser check. Current totals: 85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen.
- Run typecheck, build, tests, permission checks and the code-quality baseline locally; GitHub's own run is reported separately as unconfirmed unless you share its result.

## Technical details

N3
```sql
REVOKE EXECUTE ON FUNCTION public._prudential_canonical_detect_run(uuid, text, uuid) FROM PUBLIC, anon, authenticated;
GRANT  EXECUTE ON FUNCTION public._prudential_canonical_detect_run(uuid, text, uuid) TO service_role;
```
N6
```sql
REVOKE EXECUTE ON FUNCTION public.resubmit_return(uuid, uuid, text) FROM PUBLIC, anon, authenticated;
GRANT  EXECUTE ON FUNCTION public.resubmit_return(uuid, uuid, text) TO service_role;
```
N5: `trg_review_narrative_fields_allowlist` (BEFORE INSERT OR UPDATE on `review_narrative_fields`) plus the same nine-pair test inside `accept_review_suggestion`, exactly as in approval package v9. Pairs: applications (assessment_notes, decision_rationale, review_notes), complaints (findings, investigation_notes, resolution_notes), registrations (review_notes), returns_filed (explanations, reviewer_notes).

Pre-apply checks: `pg_proc` ACLs and inherited role membership; `pg_depend` and source search for callers of the two routines; the live `review_narrative_fields` rows still equal the nine pairs (if not, N5 stops and is reported). Before-texts saved under `.lovable/reviews/e4-b2/sql/v10/`. Evidence goes to `results/ev-e4-32/`.

Correspondence refresh: one query-key and invalidation helper shared by `useCorrespondence` and `useCorrespondenceQueue`.

Unchanged throughout: genuine business records, Apex memberships, Primary User containment, AML/CFT functional freeze, existing staff regulator assignments; no real emails, payments, publishing or scheduler activation.
