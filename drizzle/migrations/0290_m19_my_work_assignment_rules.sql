-- Internal writer: only reachable through the checked command below.
CREATE OR REPLACE FUNCTION public.supervisory_work_item_assign_apply(_work_key text, _assigned_to uuid, _assigned_team uuid, _note text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid := auth.uid();
  _type text := split_part(_work_key, ':', 1);
  _sid  text := split_part(_work_key, ':', 2);
  _obj  text;
  _before jsonb;
BEGIN
  IF _uid IS NULL OR COALESCE(current_setting('app.work_assign_checked', true), '') <> _work_key THEN
    RAISE EXCEPTION 'not_authorized: assignment must go through the assignment command' USING ERRCODE = '42501';
  END IF;
  SELECT canonical_object INTO _obj FROM public.supervisory_work_type WHERE code = _type AND is_active;
  IF _obj IS NULL OR _sid IS NULL OR _sid = '' THEN
    RAISE EXCEPTION 'not_found: this work item is not open or is outside your access' USING ERRCODE = 'P0002';
  END IF;

  SELECT to_jsonb(a) INTO _before FROM public.supervisory_work_assignment a WHERE a.work_key = _work_key;

  INSERT INTO public.supervisory_work_assignment
    (work_key, work_type, source_object, source_id, assigned_to, assigned_team, note, assigned_by, assigned_at)
  VALUES (_work_key, _type, _obj, _sid::uuid, _assigned_to, _assigned_team, NULLIF(btrim(COALESCE(_note,'')),''), _uid, now())
  ON CONFLICT (work_key) DO UPDATE
    SET assigned_to = EXCLUDED.assigned_to,
        assigned_team = EXCLUDED.assigned_team,
        note = EXCLUDED.note,
        assigned_by = EXCLUDED.assigned_by,
        assigned_at = now();

  PERFORM public.log_compliance_audit(
    'UPDATE'::public.compliance_audit_action,
    'supervisory_work_assignment',
    _work_key,
    _before,
    (SELECT to_jsonb(a) FROM public.supervisory_work_assignment a WHERE a.work_key = _work_key),
    COALESCE(NULLIF(btrim(COALESCE(_note,'')),''), 'Supervisory work assignment'));

  PERFORM set_config('app.work_assign_checked', '', true);
  RETURN jsonb_build_object('work_key', _work_key, 'assigned_to', _assigned_to,
                            'assigned_team', _assigned_team, 'assigned_at', now());
END $function$;
REVOKE EXECUTE ON FUNCTION public.supervisory_work_item_assign_apply(text, uuid, uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.supervisory_work_item_assign_apply(text, uuid, uuid, text) TO authenticated, service_role;

-- Checked command: runs with the caller's own read access, so an item the caller cannot read is "not found".
CREATE OR REPLACE FUNCTION public.supervisory_work_item_assign(_work_key text, _assigned_to uuid DEFAULT NULL::uuid, _assigned_team uuid DEFAULT NULL::uuid, _note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY INVOKER
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid := auth.uid();
  _item record;
  _manager boolean;
BEGIN
  IF _uid IS NULL THEN
    RAISE EXCEPTION 'not_authorized: authentication required' USING ERRCODE = '42501';
  END IF;
  IF NOT public.is_internal_staff(_uid) THEN
    RAISE EXCEPTION 'not_authorized: assigning supervisory work is restricted to internal staff' USING ERRCODE = '42501';
  END IF;
  IF _assigned_to IS NULL AND _assigned_team IS NULL THEN
    RAISE EXCEPTION 'invalid_input: an officer or a team must be supplied' USING ERRCODE = '22023';
  END IF;

  SELECT w.work_key, w.domain_code, w.effective_owner_id, w.is_unassigned
    INTO _item
    FROM public.supervisory_work_item w
   WHERE w.work_key = _work_key
   LIMIT 1;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'not_found: this work item is not open or is outside your access' USING ERRCODE = 'P0002';
  END IF;

  _manager := public.has_any_permission(_uid, ARRAY[
      'supervisory_spine.edit','supervisory_spine.assign','aml_supervision.assessment_manage',
      'aml_supervision.remediation_manage','prudential_supervision.manage_remediation',
      'market_conduct.approve','inspection_management.edit']);

  IF NOT _manager THEN
    -- Without a supervisory right: take unassigned work, or pass on your own. Never AML/CFT, never a team.
    IF COALESCE(_item.domain_code,'') = 'AML_CFT'
       OR _assigned_team IS NOT NULL
       OR NOT ((_item.is_unassigned AND _assigned_to = _uid)
               OR (_item.effective_owner_id = _uid AND _assigned_to IS NOT NULL)) THEN
      RAISE EXCEPTION 'not_authorized: you can take unassigned work or pass on your own work; other changes need a supervisory right'
        USING ERRCODE = '42501';
    END IF;
  END IF;

  IF _assigned_to IS NOT NULL AND NOT public.is_internal_staff(_assigned_to) THEN
    RAISE EXCEPTION 'invalid_input: the chosen person is not an internal staff member' USING ERRCODE = '22023';
  END IF;
  IF _assigned_team IS NOT NULL AND NOT EXISTS (
       SELECT 1 FROM public.regulatory_teams t
        WHERE t.id = _assigned_team AND COALESCE(t.status,'active') = 'active'
          AND (t.effective_to IS NULL OR t.effective_to > now())) THEN
    RAISE EXCEPTION 'invalid_input: the chosen team is not active' USING ERRCODE = '22023';
  END IF;
  IF (_assigned_team IS NOT NULL OR _assigned_to IS DISTINCT FROM _uid)
     AND length(btrim(COALESCE(_note,''))) < 5 THEN
    RAISE EXCEPTION 'invalid_input: a note of at least 5 characters is required' USING ERRCODE = '22023';
  END IF;

  PERFORM set_config('app.work_assign_checked', _work_key, true);
  RETURN public.supervisory_work_item_assign_apply(_work_key, _assigned_to, _assigned_team, _note);
END $function$;
REVOKE EXECUTE ON FUNCTION public.supervisory_work_item_assign(text, uuid, uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.supervisory_work_item_assign(text, uuid, uuid, text) TO authenticated, service_role;

-- A request belonging to a closed or cancelled examination is not open work.
DO $do$
DECLARE
  d text := pg_get_viewdef('public.supervisory_work_item_source'::regclass, true);
  old text := $q$WHERE upper(COALESCE(d.status, ''::text)) <> ALL (ARRAY['RECEIVED'::text, 'CLOSED'::text, 'CANCELLED'::text, 'COMPLETE'::text, 'COMPLETED'::text])$q$;
  add text := $q$ AND e.closed_at IS NULL AND (lower(COALESCE(e.stage, ''::text)) <> ALL (ARRAY['closed'::text, 'cancelled'::text, 'completed'::text]))$q$;
BEGIN
  IF position(old in d) = 0 THEN
    RAISE EXCEPTION 'work item source view: information-request branch not found';
  END IF;
  IF position(old || add in d) = 0 THEN
    EXECUTE 'CREATE OR REPLACE VIEW public.supervisory_work_item_source WITH (security_invoker = true) AS '
            || replace(d, old, old || add);
  END IF;
END $do$;