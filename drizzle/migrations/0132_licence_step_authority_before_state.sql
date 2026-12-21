-- DEF-E3-74: the browser-facing licence step looked at the licence state before the caller's
-- authority, so an unauthorised caller received a state answer instead of a permission refusal.
-- The authority rule is the same one the executor (license_lifecycle_action) applies; the
-- executor still re-checks it, so this only moves the refusal ahead of every state read.

CREATE OR REPLACE FUNCTION public.license_lifecycle_action_require_authority(_action_key text)
 RETURNS void
 LANGUAGE plpgsql
 STABLE
 SET search_path TO 'public'
AS $function$
DECLARE
  adverse boolean;
BEGIN
  -- Keep these lists identical to the authority block of license_lifecycle_action.
  adverse := _action_key IN ('REFUSE_RENEWAL','BEGIN_SUSPENSION','SUSPEND','BEGIN_REVOCATION','REVOKE',
                             'ACCEPT_SURRENDER','MARK_EXPIRED','REFUSE_SURRENDER','REFUSE_REINSTATEMENT');

  IF _action_key IN ('IMPOSE_CONDITION','VARY_CONDITION','SATISFY_CONDITION') THEN
    PERFORM public.enforce_permission('license_management','manage_conditions');
  ELSIF _action_key IN ('APPROVE_RENEWAL','REFUSE_RENEWAL') THEN
    PERFORM public.enforce_permission('license_management','approve');
  ELSIF _action_key IN ('ISSUE_NOTICE','RECORD_REPRESENTATION','CLOSE_REPRESENTATION_WINDOW',
                        'WAIVE_REPRESENTATION_PERIOD','COMPLETE_EVIDENCE_REVIEW','COMPLETE_SURRENDER_REVIEW',
                        'COMPLETE_REINSTATEMENT_VERIFICATION','CLOSE_MATTER_NO_ACTION','BEGIN_REINSTATEMENT',
                        'BEGIN_EXPIRY_REVIEW','REINSTATE') OR adverse THEN
    PERFORM public.enforce_permission('license_management','manage_license_actions');
  ELSE
    PERFORM public.enforce_permission('license_management','workflow_action');
  END IF;
END $function$;

REVOKE ALL ON FUNCTION public.license_lifecycle_action_require_authority(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.license_lifecycle_action_require_authority(text) TO service_role;

CREATE OR REPLACE FUNCTION public.license_lifecycle_step(_license_id uuid, _action_key text, _payload jsonb DEFAULT '{}'::jsonb, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_avail jsonb; v_offer jsonb; req jsonb; f jsonb; fv text; v_gates jsonb;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE='42501'; END IF;

  -- Authority first: an unauthorised caller is refused before any licence state is read.
  PERFORM public.license_lifecycle_action_require_authority(_action_key);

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

  RETURN public.license_lifecycle_action(_license_id, _action_key, COALESCE(_payload,'{}'::jsonb), _reason);
END $function$;