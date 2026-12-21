-- DEF-E3-125: a licence review opened without a legal basis (for example an expiry review
-- opened by the daily expiry check) could never be decided: the decision step asks for the
-- legal basis, but the step was judged against the review as stored, where it was still empty.
-- The legal basis given on the decision step is now recorded on the open review first.
-- It never replaces a recorded legal basis, runs only after the caller's authority is
-- confirmed, and is rolled back with the step if the step is refused.
CREATE OR REPLACE FUNCTION public.license_lifecycle_step(_license_id uuid, _action_key text, _payload jsonb DEFAULT '{}'::jsonb, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_avail jsonb; v_offer jsonb; req jsonb; f jsonb; fv text; v_gates jsonb;
  v_result jsonb;
  v_governed_actor uuid;
  v_legal text;
  v_step_kind text;
BEGIN
  -- Governed final approval only: server connection, trusted decision context and
  -- a verified approver. Nothing a signed-in or signed-out browser caller can set.
  IF auth.uid() IS NULL
     AND COALESCE(current_setting('app.workflow_mutation_context', true), '') = 'trusted'
     AND COALESCE(
           NULLIF(current_setting('request.jwt.claim.role', true), ''),
           (NULLIF(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role'),
           current_user) = 'service_role' THEN
    v_governed_actor := public.workflow_effect_actor();
    IF v_governed_actor IS NOT NULL THEN
      PERFORM set_config('request.jwt.claim.sub', v_governed_actor::text, true);
    END IF;
  END IF;

  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE='42501'; END IF;

  -- Authority first: an unauthorised caller is refused before any licence state is read.
  PERFORM public.license_lifecycle_action_require_authority(_action_key);

  -- A planned status change whose date has arrived is applied before the licence state is judged.
  PERFORM public.license_apply_due_status_change(_license_id);

  -- The legal basis given on a decision step is recorded on the open review it decides,
  -- only where none is recorded yet.
  v_legal := NULLIF(btrim(COALESCE(_payload->>'legal_basis','')), '');
  v_step_kind := CASE _action_key
                   WHEN 'SUSPEND' THEN 'suspension'
                   WHEN 'REVOKE' THEN 'revocation'
                   WHEN 'REINSTATE' THEN 'reinstatement'
                   WHEN 'REFUSE_REINSTATEMENT' THEN 'reinstatement'
                   WHEN 'ACCEPT_SURRENDER' THEN 'surrender'
                   WHEN 'REFUSE_SURRENDER' THEN 'surrender'
                   WHEN 'MARK_EXPIRED' THEN 'expiry'
                   ELSE NULL END;
  IF v_legal IS NOT NULL AND v_step_kind IS NOT NULL THEN
    UPDATE public.license_lifecycle_matters m
       SET legal_basis = v_legal, updated_at = now()
     WHERE m.license_id = _license_id
       AND m.status = 'open'
       AND m.matter_kind = v_step_kind
       AND btrim(COALESCE(m.legal_basis, '')) = ''
       AND (COALESCE(_payload->>'matter_id','') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
            OR m.id = (_payload->>'matter_id')::uuid);
  END IF;

  v_avail := public.license_lifecycle_available_actions(_license_id);
  SELECT a INTO v_offer FROM jsonb_array_elements(v_avail) a
   WHERE a->>'key' = _action_key
     AND (_payload->>'matter_id' IS NULL OR a->>'matter_id' IS NULL OR a->>'matter_id' = _payload->>'matter_id')
   LIMIT 1;

  IF v_offer IS NULL AND _action_key NOT IN ('IMPOSE_CONDITION','VARY_CONDITION','SATISFY_CONDITION') THEN
    RAISE EXCEPTION 'INVALID_FROM_STATE' USING ERRCODE='22023',
      DETAIL = 'Action ' || _action_key || ' is not available for this licence in its current state.';
  END IF;

  IF v_offer IS NOT NULL THEN
    req := public.license_action_input_requirements(_license_id, _action_key, v_offer->>'matter_kind');
    FOR f IN SELECT value FROM jsonb_array_elements(req) LOOP
      IF COALESCE((f->>'required')::boolean, false) THEN
        fv := NULLIF(btrim(COALESCE(_payload->>(f->>'key'), '')), '');
        IF fv IS NULL THEN
          RAISE EXCEPTION 'FIELD_REQUIRED' USING ERRCODE='22023',
            DETAIL = (f->>'label') || ' is required for ' || _action_key || '.';
        END IF;
      END IF;
    END LOOP;
  END IF;

  -- A.15–A.18: outstanding blocking fees / incomplete verification stop
  -- every determinative or renewal-granting step.
  IF _action_key IN ('APPROVE_RENEWAL','APPROVE_VARIATION','DECIDE_SUSPENSION','DECIDE_REVOCATION',
                     'DECIDE_REINSTATEMENT','ACCEPT_SURRENDER') THEN
    v_gates := public.license_lifecycle_gates(_license_id, NULLIF(_payload->>'matter_id','')::uuid);
    IF jsonb_array_length(v_gates) > 0 THEN
      RAISE EXCEPTION 'BLOCKED' USING ERRCODE='22023',
        DETAIL = (SELECT string_agg(b->>'label', '; ') FROM jsonb_array_elements(v_gates) b);
    END IF;
  END IF;

  v_result := public.license_lifecycle_action(_license_id, _action_key, COALESCE(_payload,'{}'::jsonb), _reason);

  -- The approver identity is lent to this step only, never to what follows it.
  IF v_governed_actor IS NOT NULL THEN
    PERFORM set_config('request.jwt.claim.sub', '', true);
  END IF;

  RETURN v_result;
END $function$;