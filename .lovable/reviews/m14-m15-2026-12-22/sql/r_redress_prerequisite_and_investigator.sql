-- Redress needs the outcome review stage (server rule).
CREATE OR REPLACE FUNCTION public.complaint_redress_save(_payload jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_cid uuid := nullif(_payload->>'complaint_id','')::uuid;
        v_id uuid := nullif(_payload->>'id','')::uuid;
        t public.complaint_redress_types; r public.complaint_redress;
        v_exp int := nullif(_payload->>'expected_row_version','')::int;
BEGIN
  IF v_cid IS NULL AND v_id IS NOT NULL THEN
    SELECT complaint_id INTO v_cid FROM public.complaint_redress WHERE id=v_id;
  END IF;
  IF v_cid IS NULL THEN RAISE EXCEPTION 'complaint_required' USING ERRCODE='22023'; END IF;
  PERFORM public.mc03_guard(v_cid,'edit');

  SELECT * INTO t FROM public.complaint_redress_types
   WHERE id = nullif(_payload->>'redress_type_id','')::uuid AND is_active;
  IF t.id IS NULL THEN RAISE EXCEPTION 'redress_type_required' USING ERRCODE='22023'; END IF;
  IF coalesce(btrim(_payload->>'affected_party_label'),'')='' THEN
    RAISE EXCEPTION 'affected_party_required' USING ERRCODE='22023'; END IF;
  IF coalesce(btrim(_payload->>'action_required'),'')='' THEN
    RAISE EXCEPTION 'action_required_required' USING ERRCODE='22023'; END IF;
  IF t.requires_amount AND coalesce((nullif(_payload->>'amount',''))::numeric,0) <= 0 THEN
    RAISE EXCEPTION 'amount_required' USING ERRCODE='22023'; END IF;
  IF t.requires_due_date AND nullif(_payload->>'due_date','') IS NULL THEN
    RAISE EXCEPTION 'due_date_required' USING ERRCODE='22023'; END IF;

  IF v_id IS NULL THEN
    -- Redress is recorded as part of the outcome review: never before the complaint is ready for
    -- outcome review, and never after that review has been submitted (same rule as the screen).
    IF NOT coalesce((public.complaint_outcome_gate(v_cid)->>'ok')::boolean, false) THEN
      RAISE EXCEPTION 'outcome_review_required' USING ERRCODE='22023',
        HINT='Redress can be recorded only once the complaint is ready for outcome review.';
    END IF;
    IF EXISTS (SELECT 1 FROM public.complaint_outcomes o
                WHERE o.complaint_id=v_cid AND o.is_current AND o.status='SUBMITTED') THEN
      RAISE EXCEPTION 'outcome_locked' USING ERRCODE='22023',
        HINT='The outcome review is already submitted; redress cannot be added to it.';
    END IF;
    INSERT INTO public.complaint_redress(
      complaint_id, allegation_id, party_id, affected_party_label, redress_type_id,
      amount, currency, action_required, responsible_entity, responsible_licensee_id,
      due_date, is_required, rationale, created_by, updated_by,
      outcome_id)
    VALUES (v_cid,
      nullif(_payload->>'allegation_id','')::uuid,
      nullif(_payload->>'party_id','')::uuid,
      btrim(_payload->>'affected_party_label'), t.id,
      nullif(_payload->>'amount','')::numeric,
      coalesce(nullif(btrim(_payload->>'currency'),''), CASE WHEN t.requires_amount THEN public.monetary_base_currency() ELSE NULL END),
      btrim(_payload->>'action_required'),
      nullif(btrim(_payload->>'responsible_entity'),''),
      nullif(_payload->>'responsible_licensee_id','')::uuid,
      nullif(_payload->>'due_date','')::date,
      coalesce((_payload->>'is_required')::boolean,true),
      nullif(btrim(_payload->>'rationale'),''),
      auth.uid(), auth.uid(),
      (SELECT id FROM public.complaint_outcomes WHERE complaint_id=v_cid AND is_current))
    RETURNING id INTO v_id;
  ELSE
    SELECT * INTO r FROM public.complaint_redress WHERE id=v_id FOR UPDATE;
    IF r.id IS NULL THEN RAISE EXCEPTION 'redress_not_found' USING ERRCODE='P0002'; END IF;
    IF r.status IN ('VERIFIED','CANCELLED') THEN
      RAISE EXCEPTION 'redress_locked' USING ERRCODE='22023'; END IF;
    IF v_exp IS NOT NULL AND v_exp <> r.row_version THEN
      RAISE EXCEPTION 'stale_state' USING ERRCODE='40001'; END IF;
    UPDATE public.complaint_redress SET
      allegation_id = nullif(_payload->>'allegation_id','')::uuid,
      party_id = nullif(_payload->>'party_id','')::uuid,
      affected_party_label = btrim(_payload->>'affected_party_label'),
      redress_type_id = t.id,
      amount = nullif(_payload->>'amount','')::numeric,
      currency = coalesce(nullif(btrim(_payload->>'currency'),''), currency),
      action_required = btrim(_payload->>'action_required'),
      responsible_entity = nullif(btrim(_payload->>'responsible_entity'),''),
      responsible_licensee_id = nullif(_payload->>'responsible_licensee_id','')::uuid,
      due_date = nullif(_payload->>'due_date','')::date,
      is_required = coalesce((_payload->>'is_required')::boolean, is_required),
      rationale = nullif(btrim(_payload->>'rationale'),''),
      status = coalesce(nullif(_payload->>'status',''), status),
      row_version = r.row_version+1, updated_by = auth.uid()
    WHERE id=v_id;
  END IF;

  INSERT INTO public.audit_logs(user_id,action,entity_type,entity_id,new_value)
  VALUES (auth.uid(),'complaint.redress.saved','complaint',v_cid,jsonb_build_object('redress_id',v_id));
  RETURN v_id;
END; $function$;

-- The officer assigned to an investigation may progress their own case when they hold the
-- investigation workspace right; opening, assigning and closure approval keep their own rules.
CREATE OR REPLACE FUNCTION public.conduct_investigation_can_progress(_uid uuid, _investigation_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT public.has_permission(_uid, 'market_conduct', 'initiate_investigation')
      OR (public.has_permission(_uid, 'market_conduct_investigation', 'access_investigation_workspace')
          AND EXISTS (SELECT 1 FROM public.conduct_investigations i
                       WHERE i.id = _investigation_id AND i.assigned_investigator = _uid));
$fn$;
REVOKE ALL ON FUNCTION public.conduct_investigation_can_progress(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.conduct_investigation_can_progress(uuid, uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.conduct_investigation_available_actions(_investigation_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid := auth.uid();
  _s record;
  _can boolean;
  _blockers jsonb;
  _out jsonb := '[]'::jsonb;
BEGIN
  IF _uid IS NULL THEN RETURN _out; END IF;
  SELECT * INTO _s FROM public.v_conduct_investigation_state WHERE id = _investigation_id;
  IF _s IS NULL THEN RETURN _out; END IF;
  _can := public.conduct_investigation_can_progress(_uid, _investigation_id);
  IF NOT _can OR _s.is_terminal THEN RETURN _out; END IF;
  _blockers := public.conduct_investigation_blockers(_investigation_id);

  IF _s.assigned_to IS NULL THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code', 'ASSIGN_OWNER', 'label', 'Assign investigating officer',
      'variant', 'default', 'enabled', true, 'blocked_reason', NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name', 'assigned_investigator', 'label', 'Investigating officer', 'type', 'user', 'required', true))));
  END IF;

  IF _s.stage = 'INTAKE' THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code', 'RECORD_PLAN', 'label', 'Record scope, legal basis and plan',
      'variant', 'outline', 'enabled', true, 'blocked_reason', NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name', 'scope', 'label', 'Investigation scope', 'type', 'textarea', 'required', true, 'min_length', 20),
        jsonb_build_object('name', 'legal_basis', 'label', 'Legal basis', 'type', 'textarea', 'required', true, 'min_length', 10),
        jsonb_build_object('name', 'investigation_plan', 'label', 'Investigation plan', 'type', 'textarea', 'required', false),
        jsonb_build_object('name', 'due_date', 'label', 'Target completion date', 'type', 'date', 'required', true))));

    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code', 'BEGIN_EVIDENCE', 'label', 'Begin evidence gathering',
      'variant', 'default',
      'enabled', (_blockers = '[]'::jsonb),
      'blocked_reason', CASE WHEN _blockers = '[]'::jsonb THEN NULL
        ELSE 'Owner, scope, legal basis and target date must be recorded first' END,
      'inputs', '[]'::jsonb));
  END IF;

  IF _s.stage = 'EVIDENCE' THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code', 'BEGIN_ANALYSIS', 'label', 'Move to analysis',
      'variant', 'default',
      'enabled', (_s.evidence_count > 0),
      'blocked_reason', CASE WHEN _s.evidence_count > 0 THEN NULL
        ELSE 'Record at least one item of evidence before analysis' END,
      'inputs', jsonb_build_array(
        jsonb_build_object('name', 'note', 'label', 'Analysis entry note', 'type', 'textarea', 'required', false))));
  END IF;

  IF _s.stage = 'ANALYSIS' THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code', 'PROPOSE_OUTCOME', 'label', 'Record proposed outcome',
      'variant', 'default', 'enabled', true, 'blocked_reason', NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name', 'outcome', 'label', 'Proposed outcome', 'type', 'textarea', 'required', true, 'min_length', 20))));
  END IF;

  IF _s.stage = 'PROPOSED_OUTCOME' THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code', 'RETURN_TO_ANALYSIS', 'label', 'Return to analysis',
      'variant', 'outline', 'enabled', true, 'blocked_reason', NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name', 'note', 'label', 'Reason for further analysis', 'type', 'textarea', 'required', true, 'min_length', 10))));
  END IF;

  RETURN _out;
END; $function$;

CREATE OR REPLACE FUNCTION public.conduct_investigation_step(_investigation_id uuid, _action_code text, _payload jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid;
  _actions jsonb;
  _action jsonb;
  _before jsonb;
  _after jsonb;
  _new_status text;
BEGIN
  _uid := auth.uid();
  IF _uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
  END IF;
  IF NOT public.conduct_investigation_can_progress(_uid, _investigation_id) THEN
    RAISE EXCEPTION 'Permission denied: market_conduct.initiate_investigation' USING ERRCODE = '42501';
  END IF;
  _actions := public.conduct_investigation_available_actions(_investigation_id);
  SELECT a INTO _action FROM jsonb_array_elements(_actions) a
   WHERE a->>'action_code' = _action_code;
  IF _action IS NULL THEN
    RAISE EXCEPTION 'Action % is not available for this investigation', _action_code USING ERRCODE = '42501';
  END IF;
  IF NOT coalesce((_action->>'enabled')::boolean, false) THEN
    RAISE EXCEPTION '%', coalesce(_action->>'blocked_reason', 'Action is blocked') USING ERRCODE = '22023';
  END IF;

  SELECT to_jsonb(i) INTO _before FROM public.conduct_investigations i WHERE i.id = _investigation_id;

  IF _action_code = 'ASSIGN_OWNER' THEN
    IF coalesce(nullif(_payload->>'assigned_investigator', ''), '') = '' THEN
      RAISE EXCEPTION 'An investigating officer is required' USING ERRCODE = '22023';
    END IF;
    UPDATE public.conduct_investigations
       SET assigned_investigator = (_payload->>'assigned_investigator')::uuid, updated_at = now()
     WHERE id = _investigation_id;

  ELSIF _action_code = 'RECORD_PLAN' THEN
    IF coalesce(length(btrim(_payload->>'scope')), 0) < 20
       OR coalesce(length(btrim(_payload->>'legal_basis')), 0) < 10
       OR coalesce(nullif(_payload->>'due_date', ''), '') = '' THEN
      RAISE EXCEPTION 'Scope (min 20 chars), legal basis (min 10 chars) and target date are required'
        USING ERRCODE = '22023';
    END IF;
    UPDATE public.conduct_investigations
       SET scope = btrim(_payload->>'scope'),
           legal_basis = btrim(_payload->>'legal_basis'),
           investigation_plan = coalesce(nullif(btrim(_payload->>'investigation_plan'), ''), investigation_plan),
           due_date = (_payload->>'due_date')::date,
           updated_at = now()
     WHERE id = _investigation_id;

  ELSIF _action_code IN ('BEGIN_EVIDENCE', 'BEGIN_ANALYSIS', 'RETURN_TO_ANALYSIS') THEN
    _new_status := CASE _action_code
      WHEN 'BEGIN_EVIDENCE' THEN 'evidence_gathering'
      ELSE 'analysis' END;
    IF _action_code = 'RETURN_TO_ANALYSIS' AND coalesce(length(btrim(_payload->>'note')), 0) < 10 THEN
      RAISE EXCEPTION 'A reason of at least 10 characters is required' USING ERRCODE = '22023';
    END IF;
    UPDATE public.conduct_investigations
       SET status = _new_status, updated_at = now()
     WHERE id = _investigation_id;

  ELSIF _action_code = 'PROPOSE_OUTCOME' THEN
    IF coalesce(length(btrim(_payload->>'outcome')), 0) < 20 THEN
      RAISE EXCEPTION 'A proposed outcome of at least 20 characters is required' USING ERRCODE = '22023';
    END IF;
    UPDATE public.conduct_investigations
       SET outcome = btrim(_payload->>'outcome'), status = 'proposed_outcome', updated_at = now()
     WHERE id = _investigation_id;

  ELSE
    RAISE EXCEPTION 'Unsupported action %', _action_code USING ERRCODE = '22023';
  END IF;

  SELECT to_jsonb(i) INTO _after FROM public.conduct_investigations i WHERE i.id = _investigation_id;
  PERFORM public.log_compliance_audit(
    'WORKFLOW_TRANSITION', 'conduct_investigation', _investigation_id, _before, _after,
    _action_code || coalesce(' — ' || nullif(btrim(_payload->>'note'), ''), ''));

  RETURN public.conduct_investigation_case(_investigation_id);
END; $function$;
