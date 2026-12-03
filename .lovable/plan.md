# Bulk intake: Step 1 (approved) and corrected Step 2 for final approval

Nothing below has run: the project is still in plan mode, where I cannot change code or the database. Approving this card switches to build mode; Step 1 runs first, Step 2 only on your final approval, and DS-2 stage 4, N1, S7, Primary User checks and the functional blockers proceed in the same round without waiting for bulk intake.

## Step 1 (approved, no database change)
Upload service and screen actions require the existing Application Management "Import" permission. No role is granted it; the complaint permission is never restored. Until you name a role, only a Super Administrator can use bulk intake.

## What the reads changed in Step 2
- Bulk intake is switched off for all six workflow types today, so no batch can commit. That is the containment while this is open.
- Normal creation requires the applicant's approved registration; sector, sub-sector, category, licence type and regulator all come from that registration. The routine now does the same and ignores any uploaded regulator or licence type.
- Only three routines can approve or reject an application; all record a workflow action. One of them does not publish its actor for backend calls, so the actor resolver is extended.
- History holds no approval or rejection by an application's own applicant (only 2 self-withdrawals), so the separation rule breaks no existing record.

## Impact
- New records only; existing applications, audit entries and assignments are not rewritten.
- A row is created only for an active account with an applicant or institution role, an approved registration, no open application for it, an active sector with an active regulator, and (for another person) an institution the officer fully covers plus the sector's regulator in the officer's scope.
- Whole batch or nothing; a retried batch returns the first result and creates nothing.
- Approve, reject and step-advancing "save comment" are refused for the filing officer and for the applicant of any application, on every path, Super Administrator included. An unidentified backend actor is refused on bulk-filed applications. Submission, withdrawal, return for correction, information requests and routing are untouched.
- Drafts stay unassigned, as all 60 existing applications are.

## Rollback
1. Bulk intake stays off for every workflow type and the service refuses commits.
2. Remove the commit routine only.
3. Origin and batch records, both guards and the Import gate stay. A guard that blocks a legitimate decision is corrected by a new change, never dropped. No rollback step grants anything to signed-in or signed-out roles.

## Tests before I ask for final approval
Run inside a cancelled transaction as the TEST super administrator, plus unit tests: uploaded regulator ignored; no registration, inactive account, open application, uncovered institution, out-of-scope regulator each refused; retry returns same batch; audit failure leaves no application; filer and applicant refused on approve/reject through all three routines and a backend call; applicant submission and routing still work. Signed-in positive, negative and cross-regulator uploads need a QA staff session (QA-B2 for cross-regulator).

## Technical details: corrected SQL

```sql
CREATE TABLE public.application_bulk_intake_batch (
  batch_key uuid PRIMARY KEY, filed_by uuid NOT NULL, workflow_type text NOT NULL,
  payload_hash text NOT NULL, result jsonb, created_at timestamptz NOT NULL DEFAULT now());
CREATE TABLE public.application_bulk_intake_origin (
  application_id uuid PRIMARY KEY REFERENCES public.applications(id),
  batch_key uuid NOT NULL REFERENCES public.application_bulk_intake_batch(batch_key),
  filed_by uuid NOT NULL, applicant_id uuid NOT NULL, institution_id uuid,
  registration_id uuid NOT NULL, regulator_id uuid NOT NULL,
  authority text NOT NULL CHECK (authority IN ('own_account','regulator_scope','super_administrator')),
  created_at timestamptz NOT NULL DEFAULT now());
GRANT SELECT, INSERT, UPDATE ON public.application_bulk_intake_batch TO service_role;
GRANT SELECT, INSERT ON public.application_bulk_intake_origin TO service_role;
ALTER TABLE public.application_bulk_intake_batch ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.application_bulk_intake_origin ENABLE ROW LEVEL SECURITY;

CREATE FUNCTION public.application_bulk_intake_commit(_actor uuid, _batch_key uuid, _workflow_type text, _rows jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_super boolean := public.is_super_admin(_actor); v_hash text := md5(_rows::text);
  v_prev record; r jsonb; v_ap uuid; v_inst uuid; v_auth text; v_reg record; v_sec record;
  v_sub text; v_cat text; v_data jsonb; v_app record; v_out jsonb := '[]'::jsonb;
BEGIN
  IF _actor IS NULL OR _batch_key IS NULL THEN RAISE EXCEPTION 'ACTOR_AND_BATCH_KEY_REQUIRED' USING ERRCODE='42501'; END IF;
  IF NOT (v_super OR public.has_permission(_actor,'application_management','import')) THEN
    RAISE EXCEPTION 'BULK_INTAKE_FORBIDDEN' USING ERRCODE='42501'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.approval_workflow_types t WHERE t.key=_workflow_type
       AND t.key='pre_application' AND t.is_active AND t.bulk_intake_enabled) THEN
    RAISE EXCEPTION 'BULK_INTAKE_NOT_ENABLED'; END IF;
  IF jsonb_typeof(_rows)<>'array' OR jsonb_array_length(_rows) NOT BETWEEN 1 AND 500 THEN
    RAISE EXCEPTION 'BULK_INTAKE_BAD_ROWS'; END IF;
  INSERT INTO public.application_bulk_intake_batch(batch_key,filed_by,workflow_type,payload_hash)
    VALUES (_batch_key,_actor,_workflow_type,v_hash) ON CONFLICT (batch_key) DO NOTHING;
  IF NOT FOUND THEN
    SELECT * INTO v_prev FROM public.application_bulk_intake_batch WHERE batch_key=_batch_key;
    IF v_prev.filed_by<>_actor OR v_prev.payload_hash<>v_hash OR v_prev.result IS NULL THEN
      RAISE EXCEPTION 'BATCH_KEY_REUSED' USING ERRCODE='42501'; END IF;
    RETURN v_prev.result || jsonb_build_object('replayed', true);
  END IF;
  FOR r IN SELECT * FROM jsonb_array_elements(_rows) LOOP
    v_ap := (r->>'applicant_id')::uuid; v_inst := NULL; v_auth := NULL;
    IF NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id=v_ap AND p.status='active')
       OR NOT (public.has_role(v_ap,'applicant') OR public.has_role(v_ap,'pre_licensee')
            OR public.has_role(v_ap,'licensee_primary') OR public.has_role(v_ap,'licensee_secondary')) THEN
      RAISE EXCEPTION 'APPLICANT_NOT_ELIGIBLE row %', r->>'row_number' USING ERRCODE='42501'; END IF;
    SELECT m.entity_id INTO v_inst FROM public.entity_user_memberships m
      JOIN public.licensees l ON l.id=m.entity_id AND l.merged_into_entity_id IS NULL
     WHERE m.user_id=v_ap AND m.status='APPROVED'
       AND public.entity_membership_current(m.status,m.effective_from,m.effective_to)
     ORDER BY m.approved_at DESC NULLS LAST LIMIT 1;
    IF v_inst IS NULL THEN
      SELECT p.licensee_id INTO v_inst FROM public.profiles p JOIN public.licensees l
        ON l.id=p.licensee_id AND l.merged_into_entity_id IS NULL WHERE p.id=v_ap; END IF;
    SELECT g.id, g.registration_reference, g.sector_id, g.sub_sector_id, g.category_id INTO v_reg
      FROM public.registrations g WHERE g.user_id=v_ap AND lower(g.status)='approved'
     ORDER BY g.created_at DESC LIMIT 1;
    IF NOT FOUND THEN RAISE EXCEPTION 'REGISTRATION_REQUIRED row %', r->>'row_number' USING ERRCODE='42501'; END IF;
    IF EXISTS (SELECT 1 FROM public.registration_licensing_handoffs h JOIN public.applications a
         ON a.id=h.application_id WHERE h.registration_id=v_reg.id AND a.status IN ('draft','in_progress',
         'resubmission_requested','resubmission_required','query_raised','returned_for_correction','info_requested')) THEN
      RAISE EXCEPTION 'OPEN_APPLICATION_EXISTS row %', r->>'row_number'; END IF;
    SELECT s.name, s.regulator_id INTO v_sec FROM public.sectors s JOIN public.regulators g
      ON g.id=s.regulator_id AND g.status='active' WHERE s.id=v_reg.sector_id AND s.status='active';
    SELECT b.name INTO v_sub FROM public.sub_sectors b
     WHERE b.id=v_reg.sub_sector_id AND b.sector_id=v_reg.sector_id AND b.status='active';
    SELECT c.name INTO v_cat FROM public.categories c
     WHERE c.id=v_reg.category_id AND c.sub_sector_id=v_reg.sub_sector_id AND c.status='active';
    IF v_sec.regulator_id IS NULL OR v_sub IS NULL OR v_cat IS NULL THEN
      RAISE EXCEPTION 'CLASSIFICATION_NOT_AVAILABLE row %', r->>'row_number'; END IF;
    v_auth := CASE WHEN v_ap=_actor THEN 'own_account' WHEN v_super THEN 'super_administrator'
      WHEN v_inst IS NOT NULL AND public.sec_actor_covers_entity(_actor,v_inst)
           AND v_sec.regulator_id = ANY (public.sec_user_regulators(_actor)) THEN 'regulator_scope' END;
    IF v_auth IS NULL THEN RAISE EXCEPTION 'APPLICANT_OUT_OF_SCOPE row %', r->>'row_number' USING ERRCODE='42501'; END IF;
    v_data := (COALESCE(r->'data','{}'::jsonb) - ARRAY['license_id','service_id','licensee_id','type',
        'is_renewal','renewal_of_license_id','regulator_id','form_template_ids','forms_data','form_version_ids'])
      || jsonb_build_object('sector_id',v_reg.sector_id,'sub_sector_id',v_reg.sub_sector_id,
        'category_id',v_reg.category_id,'sector_name',v_sec.name,'sub_sector_name',v_sub,'category_name',v_cat,
        'registration_id',v_reg.id,'registration_reference',v_reg.registration_reference,'source','bulk_intake');
    IF public.derive_application_request_kind(v_data)<>'INITIAL' THEN RAISE EXCEPTION 'INITIAL_ONLY'; END IF;
    INSERT INTO public.applications(applicant_id,license_type,status,data,regulator_id,entity_id)
      VALUES (v_ap, v_sec.name||' - '||v_sub||' - '||v_cat,'draft',v_data,v_sec.regulator_id,v_inst)
      RETURNING id, application_number INTO v_app;
    INSERT INTO public.registration_licensing_handoffs(registration_id,application_id,registration_reference,detail)
      VALUES (v_reg.id,v_app.id,v_reg.registration_reference,jsonb_build_object('source','bulk_intake'));
    INSERT INTO public.application_bulk_intake_origin VALUES
      (v_app.id,_batch_key,_actor,v_ap,v_inst,v_reg.id,v_sec.regulator_id,v_auth);
    INSERT INTO public.audit_logs(user_id,action,entity_type,entity_id,new_value,metadata)
      VALUES (_actor,'application.bulk_intake_created','application',v_app.id::text,
        jsonb_build_object('application_number',v_app.application_number),
        jsonb_build_object('batch_key',_batch_key,'submitting_officer',_actor,'applicant_id',v_ap,
          'institution_id',v_inst,'regulator_id',v_sec.regulator_id,'authority',v_auth));
    v_out := v_out || jsonb_build_object('row_number',r->'row_number','application_id',v_app.id,
      'application_number',v_app.application_number,'authority',v_auth);
  END LOOP;
  INSERT INTO public.audit_logs(user_id,action,entity_type,entity_id,new_value,metadata)
    VALUES (_actor,'application.bulk_intake','application_batch',_batch_key::text,v_out,
      jsonb_build_object('submitting_officer',_actor,'super_administrator',v_super,'created',jsonb_array_length(v_out)));
  UPDATE public.application_bulk_intake_batch
     SET result=jsonb_build_object('batch_key',_batch_key,'rows',v_out) WHERE batch_key=_batch_key;
  RETURN jsonb_build_object('batch_key',_batch_key,'rows',v_out);
END $$;
REVOKE ALL ON FUNCTION public.application_bulk_intake_commit(uuid,uuid,text,jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.application_bulk_intake_commit(uuid,uuid,text,jsonb) TO service_role;

-- workflow_resolve_actor: same body, VOLATILE, and before each RETURN:
--   PERFORM set_config('app.workflow_actor_id', <returned id>::text, true);

CREATE FUNCTION public.application_decision_separation(_app uuid, _actor uuid) RETURNS void
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_filer uuid; v_applicant uuid;
BEGIN
  SELECT a.applicant_id, o.filed_by INTO v_applicant, v_filer FROM public.applications a
    LEFT JOIN public.application_bulk_intake_origin o ON o.application_id=a.id WHERE a.id=_app;
  IF v_filer IS NOT NULL AND _actor IS NULL THEN RAISE EXCEPTION 'DECISION_ACTOR_UNKNOWN' USING ERRCODE='42501'; END IF;
  IF _actor IS NOT NULL AND _actor IN (v_filer, v_applicant) THEN
    RAISE EXCEPTION 'MAKER_CANNOT_DECIDE' USING ERRCODE='42501'; END IF;
END $$;
CREATE FUNCTION public.tg_application_action_separation() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF NEW.action_type IN ('approve','reject','save_comment') AND COALESCE(NEW.application_id,NEW.entity_id) IS NOT NULL THEN
    PERFORM public.application_decision_separation(COALESCE(NEW.application_id,NEW.entity_id), NEW.actor_id); END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER trg_application_action_separation BEFORE INSERT ON public.approval_actions
  FOR EACH ROW EXECUTE FUNCTION public.tg_application_action_separation();
CREATE FUNCTION public.tg_application_status_separation() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF NEW.status IN ('approved','rejected') AND NEW.status IS DISTINCT FROM OLD.status THEN
    PERFORM public.application_decision_separation(NEW.id, public.workflow_effect_actor()); END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER trg_application_status_separation BEFORE UPDATE OF status ON public.applications
  FOR EACH ROW EXECUTE FUNCTION public.tg_application_status_separation();
REVOKE ALL ON FUNCTION public.application_decision_separation(uuid,uuid), public.tg_application_action_separation(),
  public.tg_application_status_separation() FROM PUBLIC, anon, authenticated;
```
Rollback SQL: `DROP FUNCTION public.application_bulk_intake_commit(uuid,uuid,text,jsonb);` only.
