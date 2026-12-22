CREATE OR REPLACE FUNCTION public.supervisory_assessment_review_blockers_internal(_assessment_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _a public.supervisory_assessment; _out jsonb := '[]'::jsonb; _ready jsonb;
        _cfg uuid; _run public.supervisory_assessment_calculation_run; _open int; _pend int;
        _live_hash text;
BEGIN
  SELECT * INTO _a FROM public.supervisory_assessment WHERE id = _assessment_id;
  IF _a.id IS NULL THEN RAISE EXCEPTION 'not_found: assessment' USING ERRCODE = '22023'; END IF;

  _ready := public.supervisory_assessment_readiness_internal(_assessment_id);
  IF NOT COALESCE((_ready->>'can_submit')::boolean, false) THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'code','READINESS_INCOMPLETE','label','Assessment work is not complete',
      'detail','The server readiness contract still reports blocking checks.',
      'blocking', true, 'stage','SUBMIT'));
  END IF;

  -- New provenance rules do not rewrite sealed history. An incomplete legacy
  -- working/review record must return through the governed correction journey.
  IF _a.domain_code = 'AML_CFT'
     AND _a.status IN ('draft','returned_for_revision','submitted','reviewed')
     AND EXISTS (SELECT 1 FROM jsonb_array_elements(_ready->'checks') c
                  WHERE c->>'key' = 'DATA_QUALITY' AND (c->>'blocking')::boolean) THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'code','FACT_PROVENANCE_INCOMPLETE','label','Fact sources require correction',
      'detail','Return the assessment for correction, complete its source reference, version and evidence, then recalculate and resubmit for independent review.',
      'blocking',true,'stage','BOTH'));
  END IF;

  _cfg := public.supervisory_assessment_review_config_internal(_assessment_id);

  SELECT * INTO _run FROM public.supervisory_assessment_calculation_run
   WHERE assessment_id = _assessment_id ORDER BY run_seq DESC LIMIT 1;

  IF _cfg IS NOT NULL THEN
    IF _run.id IS NULL OR _run.status <> 'CALCULATED' THEN
      _out := _out || jsonb_build_array(jsonb_build_object(
        'code','CALCULATION_RUN_MISSING','label','No successful calculation run',
        'detail','An approved calculation policy applies, so a successful immutable calculation run must be recorded before review.',
        'blocking', true, 'stage','SUBMIT'));
    ELSE
      _live_hash := md5(public.supervisory_calc_inputs_snapshot(_assessment_id)::text);
      IF _run.inputs_hash IS DISTINCT FROM _live_hash THEN
        _out := _out || jsonb_build_array(jsonb_build_object(
          'code','CALCULATION_RUN_STALE','label','Calculation run no longer matches the assessment',
          'detail','Responses, facts or policy changed after the latest calculation run. Recalculate before submitting.',
          'blocking', true, 'stage','SUBMIT'));
      END IF;
    END IF;
  END IF;

  SELECT count(*) INTO _pend FROM public.supervisory_assessment_calculation_override
   WHERE assessment_id = _assessment_id AND status = 'PENDING_APPROVAL';
  IF _pend > 0 THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'code','OVERRIDE_UNRESOLVED','label','A rating override is still undecided',
      'detail','Decide or withdraw the proposed rating override before submission or approval.',
      'blocking', true, 'stage','BOTH'));
  END IF;

  SELECT count(*) INTO _open FROM public.supervisory_assessment_review_challenge
   WHERE assessment_id = _assessment_id AND status = 'OPEN';
  IF _open > 0 THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'code','CHALLENGE_OPEN','label','Reviewer challenges are unresolved',
      'detail', format('%s reviewer challenge(s) remain open.', _open),
      'blocking', true, 'stage','APPROVE'));
  END IF;

  RETURN _out;
END $function$
;
