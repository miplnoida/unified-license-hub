# DEF-E4-57, 58, 59: bulk intake controls, then remaining stabilization

Bulk intake is not redesigned. The restriction from DEF-E4-56 stays, and all four defects stay Fixed - Verification Pending until signed-in permitted, refused and cross-regulator uploads are checked on screen.

## What the reads showed (11:00-11:07 UTC)

| Point | Finding |
|---|---|
| Permission | A dedicated permission already exists: "Import" under Application Management. No role holds it, and the bulk intake buttons are already labelled with it. The upload service, however, checks the complaint "create" permission, which 14 roles hold. No new permission needs creating. |
| All-regulators rule | Enforced in the service through the database rule. It will also be re-checked inside the new database routine. |
| Audit | The batch entry omits applicants, ignores a failed write, and the per-application "created" entry names the applicant as actor. No batch has ever been committed. |
| Separation | None of the application decision routines checks who filed the application. There are about 20 status-changing routines open to signed-in callers. |
| Unassigned drafts | All 60 existing applications, in every status, are unassigned. Leaving bulk drafts unassigned is therefore the normal state; assignment is only read as a fallback notification recipient. |

## Step 1. DEF-E4-57 (no database change)
- The upload service requires Application Management "Import" instead of complaint "create".
- The screen shows its upload actions only to holders of "Import".
- Role impact: complaint roles lose direct access; no role gains it. Until you grant "Import" to a role, only a Super Administrator can use bulk intake.
- Granting it later is one row per role, and I will not add it without your named role. Rollback: point the service back at the old check (not recommended).

## Step 2. DEF-E4-58 and DEF-E4-59 (database change, for your approval)
One routine creates the application, its origin record and its audit entries in a single transaction, so an audit failure undoes the application. Two guards refuse a decision by the filing officer on every path.

Impact:
- New records only. No existing application, audit entry or assignment is read for change or rewritten.
- The whole batch succeeds or none of it does.
- A filing officer can never change the status of, or record a workflow action on, an application they bulk-filed for someone else, whoever it is assigned to later, Super Administrator included.
- Rows filed in the officer's own name are unaffected.
- The existing automatic "created" entry still names the applicant; the new entry beside it names the officer. History is not rewritten.

Rollback: remove the two guards and the commit routine and redeploy the previous service. The origin table and its rows are kept as audit history. The rollback grants nothing to signed-in or signed-out roles.

Open point I will settle before applying: confirm each backend-rights decision path records a workflow action (the first guard relies on it). Any path that does not is reported to you with its own fix, not silently skipped.

## Step 3. Tests and verification
- Tests: permission gate, authority recorded per row, audit failure rolls back, filer refused on decision and on status change, own-name row unaffected.
- Immediately: rights read back, signed-out calls refused, the full pipeline run locally.
- Needs a QA staff session: permitted upload, refused upload, cross-regulator upload, applicant then submits the unassigned draft, another officer decides it, the filer is refused.

## Step 4. In the same build round, in this order
1. DS-2 stage 4: enforcement SQL finalised for your review; applied only after a QA account with the second check enabled passes end to end.
2. N1 invited-account matching: exact SQL already in package v9, awaiting your approval.
3. S7: statement, screen changes, tests and rollback written.
4. Primary User integrity re-run (read-only) and the one-count difference traced.
5. Workflow final approval, Institution 360, notifications, Web User deletion: fixes that need no session first, then on-screen checks.

## Genuine blockers
- No named QA session can be opened by me. Sign in to the preview as `qa-e4-admin@qa.olras.invalid` and say so, or have a workspace owner or admin send the message.
- GitHub's own pipeline result cannot be read from here.

## Technical details: exact SQL for step 2

```sql
CREATE TABLE public.application_bulk_intake_origin (
  application_id uuid PRIMARY KEY REFERENCES public.applications(id),
  batch_id uuid NOT NULL,
  filed_by uuid NOT NULL,
  applicant_id uuid NOT NULL,
  institution_id uuid,
  authority text NOT NULL CHECK (authority IN ('own_account','regulator_scope','super_administrator')),
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT ON public.application_bulk_intake_origin TO service_role;
ALTER TABLE public.application_bulk_intake_origin ENABLE ROW LEVEL SECURITY;
CREATE INDEX application_bulk_intake_origin_filed_by_idx
  ON public.application_bulk_intake_origin (filed_by);

CREATE FUNCTION public.application_bulk_intake_commit(_actor uuid, _workflow_type text, _rows jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE
  v_batch uuid := gen_random_uuid();
  v_super boolean := public.is_super_admin(_actor);
  r jsonb; v_applicant uuid; v_inst uuid; v_auth text; v_app record;
  v_out jsonb := '[]'::jsonb;
BEGIN
  IF _actor IS NULL THEN RAISE EXCEPTION 'ACTOR_REQUIRED' USING ERRCODE='42501'; END IF;
  IF NOT (v_super OR public.has_permission(_actor,'application_management','import')) THEN
    RAISE EXCEPTION 'BULK_INTAKE_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF jsonb_typeof(_rows) <> 'array' OR jsonb_array_length(_rows) NOT BETWEEN 1 AND 500 THEN
    RAISE EXCEPTION 'BULK_INTAKE_BAD_ROWS';
  END IF;
  FOR r IN SELECT * FROM jsonb_array_elements(_rows) LOOP
    v_applicant := (r->>'applicant_id')::uuid;
    SELECT p.licensee_id INTO v_inst FROM public.profiles p WHERE p.id = v_applicant;
    IF NOT FOUND THEN RAISE EXCEPTION 'BULK_INTAKE_APPLICANT_OUT_OF_SCOPE' USING ERRCODE='42501'; END IF;
    v_auth := CASE
      WHEN v_applicant = _actor THEN 'own_account'
      WHEN v_super THEN 'super_administrator'
      WHEN v_inst IS NOT NULL AND public.sec_actor_covers_entity(_actor, v_inst) THEN 'regulator_scope'
    END;
    IF v_auth IS NULL THEN
      RAISE EXCEPTION 'BULK_INTAKE_APPLICANT_OUT_OF_SCOPE' USING ERRCODE='42501';
    END IF;
    INSERT INTO public.applications (applicant_id, license_type, status, data, regulator_id)
    VALUES (v_applicant, r->>'license_type', 'draft',
            COALESCE(r->'data','{}'::jsonb), NULLIF(r->>'regulator_id','')::uuid)
    RETURNING id, application_number INTO v_app;
    INSERT INTO public.application_bulk_intake_origin
      (application_id, batch_id, filed_by, applicant_id, institution_id, authority)
    VALUES (v_app.id, v_batch, _actor, v_applicant, v_inst, v_auth);
    INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value, metadata)
    VALUES (_actor, 'application.bulk_intake_created', 'application', v_app.id::text,
      jsonb_build_object('application_number', v_app.application_number),
      jsonb_build_object('batch_id', v_batch, 'submitting_officer', _actor,
        'applicant_id', v_applicant, 'institution_id', v_inst, 'authority', v_auth,
        'workflow_type', _workflow_type));
    v_out := v_out || jsonb_build_object('row_number', r->'row_number',
      'application_id', v_app.id, 'application_number', v_app.application_number,
      'authority', v_auth);
  END LOOP;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value, metadata)
  VALUES (_actor, 'application.bulk_intake', 'application_batch', v_batch::text, v_out,
    jsonb_build_object('workflow_type', _workflow_type, 'created', jsonb_array_length(v_out),
      'submitting_officer', _actor, 'super_administrator', v_super));
  RETURN jsonb_build_object('batch_id', v_batch, 'rows', v_out);
END $$;
REVOKE ALL ON FUNCTION public.application_bulk_intake_commit(uuid, text, jsonb)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.application_bulk_intake_commit(uuid, text, jsonb) TO service_role;

CREATE FUNCTION public.application_bulk_filer_guard_action()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF EXISTS (SELECT 1 FROM public.application_bulk_intake_origin o
              WHERE o.filed_by = NEW.actor_id AND o.applicant_id <> o.filed_by
                AND (o.application_id = NEW.application_id
                     OR o.application_id::text = NEW.entity_id::text)) THEN
    RAISE EXCEPTION 'BULK_FILER_CANNOT_DECIDE' USING ERRCODE='42501';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER trg_application_bulk_filer_guard_action
  BEFORE INSERT ON public.approval_actions
  FOR EACH ROW EXECUTE FUNCTION public.application_bulk_filer_guard_action();

CREATE FUNCTION public.application_bulk_filer_guard_status()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF NEW.status IS DISTINCT FROM OLD.status AND auth.uid() IS NOT NULL
     AND EXISTS (SELECT 1 FROM public.application_bulk_intake_origin o
                  WHERE o.application_id = NEW.id AND o.filed_by = auth.uid()
                    AND o.applicant_id <> o.filed_by) THEN
    RAISE EXCEPTION 'BULK_FILER_CANNOT_DECIDE' USING ERRCODE='42501';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER trg_application_bulk_filer_guard_status
  BEFORE UPDATE OF status ON public.applications
  FOR EACH ROW EXECUTE FUNCTION public.application_bulk_filer_guard_status();
REVOKE ALL ON FUNCTION public.application_bulk_filer_guard_action() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.application_bulk_filer_guard_status() FROM PUBLIC, anon, authenticated;
```

Rollback SQL:
```sql
DROP TRIGGER trg_application_bulk_filer_guard_status ON public.applications;
DROP TRIGGER trg_application_bulk_filer_guard_action ON public.approval_actions;
DROP FUNCTION public.application_bulk_filer_guard_status();
DROP FUNCTION public.application_bulk_filer_guard_action();
DROP FUNCTION public.application_bulk_intake_commit(uuid, text, jsonb);
-- application_bulk_intake_origin and its rows are kept.
```

Service change: `bulk-intake` gate becomes `requireUserPermission(req, "application_management", "import")`; commit calls `application_bulk_intake_commit` with the verified caller id and no longer sets `assigned_to` / `assigned_by`; validation keeps `onBehalf.ts`.
