# Consolidated approval package v7 - 3 Dec 2026

Preview and test server share one database: an approved item takes effect on both at once.

## Applied (approved 3 Dec 2026)

| # | Item | Statement / rollback | Applied as | Verified |
|---|---|---|---|---|
| 1 | Close 56 test and timing routines (`cert_*`, `rc1_*`) to ordinary accounts | `sql/v9/item1-close-test-routines.sql` / `.rollback.sql` (rollback grants the trusted server only; it never re-opens them) | change 0055 | EV-E4-29 |
| 2 | DEF-E4-31 correspondence draft read rule | `sql/v9/item2-def-e4-31-correspondence-drafts.sql` / `.rollback.sql` | change 0056 | rule read back; browser retest as QA Primary User pending a QA session |

## Awaiting separate approval (nothing below is applied)

### 1b. APPLIED 2026-12-03 (migration 0057, see EV-E4-29 addendum) - Two more routines any signed-in account can run directly (found by the re-scan; Critical)

- `supervisory_evidence_source_resolve(uuid,text,uuid,uuid)`: tells any signed-in caller whether a record with a given id exists in a supervisory source table and returns its reference and institution id. Called only from three internal routines (`supervisory_assessment_evidence_link`, `_evidence_register`, `_risk_lineage`), which run with their own rights.
- `returns_calculate_metrics(uuid)`: lets any signed-in caller trigger recalculation of the stored metrics of any filing version. Called only from `returns_submit_filing` (internal) and the test seeding routine. The formula text is validated before it runs, so it cannot run arbitrary commands.

```sql
REVOKE EXECUTE ON FUNCTION public.supervisory_evidence_source_resolve(uuid, text, uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT  EXECUTE ON FUNCTION public.supervisory_evidence_source_resolve(uuid, text, uuid, uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.returns_calculate_metrics(uuid) FROM PUBLIC, anon, authenticated;
GRANT  EXECUTE ON FUNCTION public.returns_calculate_metrics(uuid) TO service_role;
```
Rollback (never re-opens them to ordinary accounts):
```sql
GRANT EXECUTE ON FUNCTION public.supervisory_evidence_source_resolve(uuid, text, uuid, uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.returns_calculate_metrics(uuid) TO service_role;
```
Impact: none on screens (no screen or backend function calls either directly). AML/CFT: the evidence routine belongs to supervisory assessments; this changes who may call it directly, not how assessments work. Check after applying: effective rights read back; signed-out API call refused; evidence link and return submission still work for an authorised user.

### 3. DEF-E4-26 one Primary User per institution in the membership store
`sql/v8/def-e4-26-single-primary-membership.sql` / `.rollback.sql` (cancelled run, 10 checks, 2 Dec). Impact: a second approved Primary membership is refused; Apex Commercial Bank's existing two rows stay editable and untouched. Integrity check of 3 Dec (EV-E4-29) confirms Apex is the only institution with two.

### 4. Audit history kept when an account is deleted
Today the link from the audit log to the account is "set to empty on delete", which the audit log's own protection refuses, so no account with activity can be deleted. The screens now refuse cleanly and change nothing (see DEF-E4-34).
```sql
ALTER TABLE public.audit_logs DROP CONSTRAINT audit_logs_user_id_fkey;
COMMENT ON COLUMN public.audit_logs.user_id IS 'Historical account id; kept after the account is deleted (no foreign key by design).';
```
Rollback:
```sql
ALTER TABLE public.audit_logs ADD CONSTRAINT audit_logs_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE SET NULL NOT VALID;
```
Impact: audit entries keep the account id for ever; deletion of an account with activity becomes possible for an authorised officer. 66 other tables use the same "set to empty" link; none has a protection that blocks it, but each loses the actor id on deletion. Recommendation: keep deletion refused for accounts with activity (deactivate instead) and do not apply this item unless deletion of active accounts is really required.

### 5. All-regulators rule in the shared scope rules (database part of the sweep)
Finding (DEF-E4-37): only account management, portal access requests and Primary User assignment use the all-regulators rule (`sec_actor_covers_entity`). The two shared scope rules behind most officer operations do not:
- `regulatory_scope_allows` (31 routines, 9 table rules) compares the single regulator of the institution's sector with the officer's role scope.
- `supervisory_entity_scope_permits` / `_check` (64 routines, 3 table rules) accept a "view all institutions" permission or a supervision assignment.
- 119 table rules and 67 routines rely on "is regulator staff" alone, including correspondence thread visibility.

Proposed statements (two rules; everything else inherits them):
```sql
-- in regulatory_scope_allows(...9 args), directly after the record scope is derived (step 2):
--   IF _entity_id IS NOT NULL AND NOT public.sec_actor_covers_entity(_user_id, _entity_id) THEN RETURN false; END IF;
-- in supervisory_entity_scope_permits(_uid,_entity_id):
--   SELECT _entity_id IS NULL OR public.is_super_admin(_uid)
--       OR (public.sec_actor_covers_entity(_uid, _entity_id)
--           AND (has_permission(view_all_entities ...) OR public.user_has_entity_assignment(_uid, _entity_id)));
```
Full replacement text and rollback (the current definitions, saved verbatim) will be written to `sql/v9/item5-*.sql` once the owner confirms the sequencing below; they are not ready to apply today.

Impact, measured 3 Dec: 50 of 54 staff accounts have no regulator assigned. Applying item 5 now would refuse almost every officer on almost every institution operation (Super Administrators excepted), including the QA staff accounts. Required first: regulator assignments for staff (the scope-transition checklist), then item 5, then the 44 backend functions (below).

### 5b. Backend functions (code, no database change; held for the same sequencing)
Inventory of all 86 backend functions (EV-E4-29 `edge-function-sweep.md`): 3 enforce all regulators, 2 verify the institution's own user, 37 are system jobs or public endpoints with their own verification, 8 have a partial scope check, 34 check only the permission, 2 notification dispatchers accept any signed-in caller. The correction is the same one line per function (`sec_actor_covers_entity` on the record's institution). Applying it before staff have regulators has the same lock-out effect as item 5.

### 6. Other database parts
- `classification_dependency_impact`: returns only reference counts and builds its commands from a fixed list, so it cannot be abused to run commands; it has no caller check. Proposal: require `settings.view` inside the routine (text to be written with item 5).
- Read rules on `supervisory_methodology_question_rule` (0 rows) and `supervisory_evidence_basis_type` (11 reference rows): readable by any signed-in account, including institution users. Proposal: limit to regulator staff.
```sql
DROP POLICY "Signed-in staff read question rules" ON public.supervisory_methodology_question_rule;
CREATE POLICY "Signed-in staff read question rules" ON public.supervisory_methodology_question_rule FOR SELECT TO authenticated USING (public.is_internal_staff(auth.uid()));
DROP POLICY "evidence basis types are readable by signed-in staff" ON public.supervisory_evidence_basis_type;
CREATE POLICY "evidence basis types are readable by signed-in staff" ON public.supervisory_evidence_basis_type FOR SELECT TO authenticated USING (public.is_internal_staff(auth.uid()));
```
Rollback: recreate with `USING (auth.uid() IS NOT NULL)` and `USING (true)` respectively.

### 7. S7 profile visibility
Not ready (`s7-final.md`). No change.
