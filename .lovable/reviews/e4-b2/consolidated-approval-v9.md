# Consolidated approval package v9 - 3 Dec 2026 (NOTHING BELOW IS APPLIED)

Preview and test server share one database: an approved item takes effect on both at once. Each item can be approved on its own.

## N3 - DEF-E4-51 (Critical): prudential detection routine runnable by any signed-in account
Root cause: `_prudential_canonical_detect_run(uuid,text,uuid)` runs with owner rights, has no caller check and is executable by `authenticated`. It reads a named filing and writes detection runs, breaches and alerts.
Callers (read 3 Dec): `prudential_canonical_detect` and `tg_prudential_detect_on_acceptance` (both internal, owner rights) and the backend sweep `prudential-monitoring-sweep` (backend credential). No screen calls it.
```sql
REVOKE EXECUTE ON FUNCTION public._prudential_canonical_detect_run(uuid, text, uuid) FROM PUBLIC, anon, authenticated;
GRANT  EXECUTE ON FUNCTION public._prudential_canonical_detect_run(uuid, text, uuid) TO service_role;
```
Impact: none on screens; internal callers and the sweep keep working. Rollback (never re-opens it): `GRANT EXECUTE ... TO service_role;`
Check after applying: rights read back; signed-out and signed-in direct call refused; filing acceptance still records a detection run.

## N6 - DEF-E4-54 (Critical), database part: return resubmission routine callable directly with a chosen actor
Root cause: `resubmit_return(uuid,uuid,text)` runs with owner rights, trusts `_actor_id` and is executable by `authenticated`. The backend function (now with a per-return check, deployed 3 Dec) is the only caller; no screen calls the routine directly.
```sql
REVOKE EXECUTE ON FUNCTION public.resubmit_return(uuid, uuid, text) FROM PUBLIC, anon, authenticated;
GRANT  EXECUTE ON FUNCTION public.resubmit_return(uuid, uuid, text) TO service_role;
```
Impact: none on screens. Rollback (never re-opens it): `GRANT EXECUTE ... TO service_role;`

## N5 - DEF-E4-53 (Critical): "accept suggestion" writes to whatever table and column the field registry names
Root cause: `accept_review_suggestion` builds its update from `review_narrative_fields.table_name/column_name`, which workflow configuration managers can edit. Live registry today holds 9 pairs: applications (assessment_notes, decision_rationale, review_notes), complaints (findings, investigation_notes, resolution_notes), registrations (review_notes), returns_filed (explanations, reviewer_notes).
```sql
CREATE OR REPLACE FUNCTION public.trg_review_narrative_fields_allowlist() RETURNS trigger
LANGUAGE plpgsql SET search_path TO 'public' AS $$
BEGIN
  IF (NEW.table_name, NEW.column_name) NOT IN (
       ('applications','assessment_notes'), ('applications','decision_rationale'), ('applications','review_notes'),
       ('complaints','findings'), ('complaints','investigation_notes'), ('complaints','resolution_notes'),
       ('registrations','review_notes'), ('returns_filed','explanations'), ('returns_filed','reviewer_notes')) THEN
    RAISE EXCEPTION 'REVIEW_FIELD_NOT_ALLOWED' USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER trg_review_narrative_fields_allowlist BEFORE INSERT OR UPDATE ON public.review_narrative_fields
  FOR EACH ROW EXECUTE FUNCTION public.trg_review_narrative_fields_allowlist();
-- and, inside accept_review_suggestion directly after the registry lookup, the same pair test:
--   IF (_tbl, _col) NOT IN (<the nine pairs above>) THEN RAISE EXCEPTION 'REVIEW_UNKNOWN_FIELD'; END IF;
```
Impact: existing nine fields behave as today; a new review field needs a database change instead of a configuration edit. Rollback: `DROP TRIGGER trg_review_narrative_fields_allowlist ON public.review_narrative_fields;` (the in-routine test stays).

## N1 - DEF-E4-49 (Critical): approval of an access request attaches whichever account holds the invited email
Root cause: `entity_access_request_decide` finds the account with `SELECT id FROM profiles WHERE lower(email)=r.subject_email`. An account registered with that address after the request was submitted is attached to the institution on approval.
Proposed rule: an account is attached automatically only if it existed before the request was submitted; otherwise approval stops with a clear message and the officer provisions the person through the normal Web Users screen.
```sql
-- in entity_access_request_decide, replace the account lookup with:
--   SELECT p.id INTO v_user FROM profiles p
--    WHERE lower(p.email) = r.subject_email AND p.created_at < r.created_at LIMIT 1;
--   IF v_user IS NULL AND EXISTS (SELECT 1 FROM profiles p WHERE lower(p.email) = r.subject_email) THEN
--     RAISE EXCEPTION 'ACCOUNT_CREATED_AFTER_REQUEST: confirm the person''s identity and provision access through Web Users'
--       USING ERRCODE = '42501';
--   END IF;
```
Impact: requests naming a person who already had an account work as today; S16 containment and the single Primary User rule are untouched. Owner decision needed: is "existed before the request" the right test, or should every match require the officer's explicit confirmation? Rollback: restore the previous routine text (kept in `sql/v10/n1-entity_access_request_decide.before.sql` when applied).

## C - package v7 items 3 to 7
Unchanged; see `consolidated-approval-v7.md` (3 single Primary membership, 4 audit link on account deletion, 5/5b all-regulators shared rules, 6 remaining, 7).

## B - S7 profile visibility
Not ready: 58 profile readers are classified, but the final statement, screen changes, tests and rollback are not written. It is not offered for approval in this package.
