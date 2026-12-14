-- No application, payment, history or configuration rows are changed.
CREATE OR REPLACE FUNCTION public.application_applicant_action_policy(_status text, _submitted_at timestamptz, _payment_locked boolean)
RETURNS jsonb LANGUAGE sql IMMUTABLE SET search_path = public AS $$
  WITH s AS (SELECT lower(trim(coalesce(_status,''))) status), rules AS (
    SELECT status,
      status IN ('info_requested','query_raised','returned','returned_for_correction','resubmission_requested','resubmission_required') correction,
      status IN ('draft','in_progress','pending_payment') AND _submitted_at IS NULL unsubmitted
    FROM s
  ) SELECT jsonb_build_object(
    'can_edit', correction OR (unsubmitted AND NOT coalesce(_payment_locked,true)),
    'can_cancel', unsubmitted AND NOT coalesce(_payment_locked,true),
    'can_complete', unsubmitted OR correction,
    'payment_locked', coalesce(_payment_locked,true),
    'correction', correction,
    'message', 'This application has already been submitted or paid for and can no longer be edited or cancelled directly. Please contact the relevant department for assistance.') FROM rules;
$$;
REVOKE ALL ON FUNCTION public.application_applicant_action_policy(text,timestamptz,boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.application_applicant_action_policy(text,timestamptz,boolean) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.application_applicant_action_state_internal(_application_id uuid)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT coalesce((SELECT public.application_applicant_action_policy(a.status,a.submitted_at,
    EXISTS (SELECT 1 FROM public.payments p WHERE p.application_id=a.id AND
      (lower(coalesce(p.status,'')) IN ('completed','success','paid','verified','pending_verification')
       OR p.finance_status='under_reconciliation')))
    FROM public.applications a WHERE a.id=_application_id),
    jsonb_build_object('can_edit',false,'can_cancel',false,'can_complete',false));
$$;
REVOKE ALL ON FUNCTION public.application_applicant_action_state_internal(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.application_applicant_action_state_internal(uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.application_applicant_action_states(_application_ids uuid[])
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE v_id uuid; v_result jsonb := '{}'; v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated' USING ERRCODE='42501'; END IF;
  IF cardinality(_application_ids)>500 THEN RAISE EXCEPTION 'Too many applications'; END IF;
  FOREACH v_id IN ARRAY coalesce(_application_ids,'{}'::uuid[]) LOOP
    IF public.can_read_application(v_uid,v_id) THEN
      v_result := v_result || jsonb_build_object(v_id::text, public.application_applicant_action_state_internal(v_id));
    END IF;
  END LOOP;
  RETURN v_result;
END $$;
REVOKE ALL ON FUNCTION public.application_applicant_action_states(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.application_applicant_action_states(uuid[]) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.application_applicant_can_edit(_application_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT coalesce((public.application_applicant_action_state_internal(_application_id)->>'can_edit')::boolean,false);
$$;

-- Keep the existing locking, authority, merge, history and audit implementations.
-- Paid-but-unsubmitted drafts may save navigation/declaration metadata only;
-- forms, classification, licences and regulator ownership remain locked.
DO $patch$
DECLARE v_source text; v_old text; v_new text;
BEGIN
  v_source := pg_get_functiondef('public.application_draft_save(uuid,jsonb,text,uuid)'::regprocedure);
  v_old := 'AND NOT public.application_applicant_can_edit(_application_id) THEN';
  v_new := $replacement$AND NOT public.application_applicant_can_edit(_application_id)
     AND NOT (
       coalesce((public.application_applicant_action_state_internal(_application_id)->>'can_complete')::boolean,false)
       AND _license_type IS NULL AND _regulator_id IS NULL
       AND jsonb_typeof(_data)='object'
       AND NOT EXISTS (SELECT 1 FROM jsonb_object_keys(_data) k WHERE k NOT IN
         ('wizard_step','wizard_updated_at','last_active_form_template_id','completed_steps','review_confirmed_at','review_reconfirm_required'))
     ) THEN$replacement$;
  IF strpos(v_source,v_old)=0 THEN RAISE EXCEPTION 'Draft save guard changed; review required'; END IF;
  v_source := replace(v_source,v_old,v_new);
  v_source := replace(v_source,'This application is under regulator review and cannot be edited.',
    'This application has already been submitted or paid for and can no longer be edited or cancelled directly. Please contact the relevant department for assistance.');
  v_source := replace(v_source,'This application is not currently open for editing.',
    'This application has already been submitted or paid for and can no longer be edited or cancelled directly. Please contact the relevant department for assistance.');
  EXECUTE v_source;

  v_source := pg_get_functiondef('public.cancel_application(uuid,text)'::regprocedure);
  v_old := 'IF v_app.status NOT IN';
  v_new := $replacement$IF NOT coalesce((public.application_applicant_action_state_internal(_application_id)->>'can_cancel')::boolean,false) THEN
    RETURN jsonb_build_object('error','This application has already been submitted or paid for and can no longer be edited or cancelled directly. Please contact the relevant department for assistance.',
      'code','APPLICATION_LOCKED','http',409);
  END IF;
  IF v_app.status NOT IN$replacement$;
  IF strpos(v_source,v_old)=0 THEN RAISE EXCEPTION 'Cancel guard changed; review required'; END IF;
  EXECUTE replace(v_source,v_old,v_new);

  v_source := pg_get_functiondef('public.application_delete_draft(uuid)'::regprocedure);
  v_old := 'IF v_app.status <> ''draft'' THEN';
  v_new := $replacement$IF NOT coalesce((public.application_applicant_action_state_internal(_application_id)->>'can_cancel')::boolean,false) THEN
    RAISE EXCEPTION 'This application has already been submitted or paid for and can no longer be edited or cancelled directly. Please contact the relevant department for assistance.' USING ERRCODE='42501';
  END IF;
  IF v_app.status <> 'draft' THEN$replacement$;
  IF strpos(v_source,v_old)=0 THEN RAISE EXCEPTION 'Draft delete guard changed; review required'; END IF;
  EXECUTE replace(v_source,v_old,v_new);

  -- Retain the pre-existing staff classification rule: the new payment lock is applicant-only.
  v_source := pg_get_functiondef('public.application_classification_update(uuid,uuid,uuid,uuid,text)'::regprocedure);
  v_old := 'v_editable := public.application_applicant_can_edit(_application_id);';
  v_new := $replacement$v_editable := public.application_applicant_can_edit(_application_id)
    OR ((public.is_super_admin(v_uid) OR public.has_permission(v_uid,'application_management','edit'))
      AND (lower(coalesce(v_app.status,'draft')) IN ('info_requested','query_raised','returned','returned_for_correction','resubmission_requested','resubmission_required')
        OR (lower(coalesce(v_app.status,'draft')) IN ('draft','in_progress','pending_payment') AND v_app.submitted_at IS NULL)));$replacement$;
  IF strpos(v_source,v_old)=0 THEN RAISE EXCEPTION 'Classification guard changed; review required'; END IF;
  EXECUTE replace(v_source,v_old,v_new);
END $patch$;

CREATE OR REPLACE FUNCTION public.tg_form_responses_application_lock()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := auth.uid(); v_app uuid; v_apps uuid[] := '{}';
BEGIN
  IF v_uid IS NULL OR public.is_super_admin(v_uid) OR public.has_permission(v_uid,'application_management','edit') THEN
    RETURN coalesce(NEW,OLD);
  END IF;
  IF TG_OP IN ('UPDATE','DELETE') AND OLD.entity_type IN ('application','post_license_application') AND OLD.entity_id IS NOT NULL THEN
    v_apps := v_apps || OLD.entity_id;
  END IF;
  IF TG_OP IN ('INSERT','UPDATE') AND NEW.entity_type IN ('application','post_license_application') AND NEW.entity_id IS NOT NULL THEN
    v_apps := v_apps || NEW.entity_id;
  END IF;
  FOREACH v_app IN ARRAY v_apps LOOP
    PERFORM 1 FROM public.applications WHERE id=v_app FOR UPDATE;
    IF FOUND AND NOT public.application_applicant_can_edit(v_app) THEN
      RAISE EXCEPTION 'This application has already been submitted or paid for and can no longer be edited or cancelled directly. Please contact the relevant department for assistance.' USING ERRCODE='42501';
    END IF;
  END LOOP;
  RETURN coalesce(NEW,OLD);
END $$;

-- Metadata attachment writes, including replacement/removal, lock the same
-- application row as submission. Payment proof and RFI-response records are separate.
CREATE OR REPLACE FUNCTION public.tg_application_attachment_lifecycle_lock()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := auth.uid(); v_ref jsonb; v_refs jsonb[] := '{}'; v_app uuid;
BEGIN
  IF v_uid IS NULL OR public.is_super_admin(v_uid) OR public.has_permission(v_uid,'application_management','edit') THEN RETURN coalesce(NEW,OLD); END IF;
  IF TG_OP IN ('UPDATE','DELETE') THEN v_refs := v_refs || to_jsonb(OLD); END IF;
  IF TG_OP IN ('INSERT','UPDATE') THEN v_refs := v_refs || to_jsonb(NEW); END IF;
  FOREACH v_ref IN ARRAY v_refs LOOP
    IF v_ref->>'entity_type' IN ('application','post_license_application','form_field') THEN
      v_app := public.safe_uuid(v_ref->>'entity_id');
      PERFORM 1 FROM public.applications WHERE id=v_app FOR UPDATE;
      IF FOUND AND NOT public.application_applicant_can_edit(v_app) THEN
        RAISE EXCEPTION 'This application has already been submitted or paid for and can no longer be edited or cancelled directly. Please contact the relevant department for assistance.' USING ERRCODE='42501';
      END IF;
    END IF;
  END LOOP;
  RETURN coalesce(NEW,OLD);
END $$;
REVOKE ALL ON FUNCTION public.tg_application_attachment_lifecycle_lock() FROM PUBLIC, anon, authenticated;
CREATE TRIGGER trg_application_attachment_lifecycle_lock BEFORE INSERT OR UPDATE OR DELETE ON public.documents
FOR EACH ROW EXECUTE FUNCTION public.tg_application_attachment_lifecycle_lock();
CREATE TRIGGER trg_application_attachment_lifecycle_lock BEFORE INSERT OR UPDATE OR DELETE ON public.file_uploads
FOR EACH ROW EXECUTE FUNCTION public.tg_application_attachment_lifecycle_lock();