-- Modules 10-11 rule verification. Read-only in effect: everything runs in one
-- transaction that is rolled back. Uses whatever records the database holds and
-- reports SKIP where a prerequisite record is absent.
\set ON_ERROR_STOP 1
BEGIN;
DO $$
DECLARE _sa uuid; _entity uuid; _msg text; _dec uuid;
BEGIN
  SELECT ur.user_id INTO _sa FROM public.profiles p JOIN public.sec_user_roles ur ON ur.user_id = p.id
   WHERE public.is_super_admin(p.id) LIMIT 1;
  IF _sa IS NULL THEN RAISE NOTICE 'SKIP all: no super administrator account'; RETURN; END IF;
  PERFORM set_config('request.jwt.claims', json_build_object('sub', _sa, 'role', 'authenticated')::text, true);
  PERFORM set_config('request.jwt.claim.sub', _sa::text, true);

  -- 1. a revised review date in the past is refused
  SELECT entity_id INTO _entity FROM public.entity_risk_state WHERE domain_code = 'AML_CFT' LIMIT 1;
  IF _entity IS NULL THEN RAISE NOTICE 'SKIP 1: no AML/CFT risk of record';
  ELSE
    BEGIN
      PERFORM public.supervisory_risk_monitoring_reschedule(jsonb_build_object(
        'entity_id', _entity, 'domain_code', 'AML_CFT', 'disposition', 'RESCHEDULED',
        'revised_due_date', (current_date - 1)::text,
        'rationale', 'Verification: a review date in the past must be refused.'));
      RAISE EXCEPTION 'FAIL 1: a past review date was accepted';
    EXCEPTION WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS _msg = MESSAGE_TEXT;
      IF _msg NOT LIKE 'revised_due_date_in_past%' THEN RAISE EXCEPTION 'FAIL 1: unexpected refusal: %', _msg; END IF;
      RAISE NOTICE 'PASS 1: past review date refused';
    END;
  END IF;

  -- 2. an outcome conclusion citing evidence outside the assessment context is refused
  SELECT d.id INTO _dec FROM public.supervisory_consequence_decision d
   WHERE (public.supervisory_outcome_action_internal(d.id)->>'evaluable')::boolean
     AND NOT EXISTS (SELECT 1 FROM public.supervisory_outcome_evaluation e WHERE e.consequence_decision_id = d.id)
   LIMIT 1;
  IF _dec IS NULL THEN RAISE NOTICE 'SKIP 2: no completed, unevaluated supervisory action';
  ELSE
    BEGIN
      PERFORM public.supervisory_outcome_evaluate(jsonb_build_object(
        'consequence_decision_id', _dec, 'conclusion', 'EFFECTIVE',
        'rationale', 'Verification: evidence outside the assessment context must be refused.',
        'evidence', jsonb_build_array(jsonb_build_object('evidence_id', gen_random_uuid()))));
      RAISE EXCEPTION 'FAIL 2: evidence outside the context was accepted';
    EXCEPTION WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS _msg = MESSAGE_TEXT;
      IF _msg NOT LIKE 'evidence_not_in_context%' THEN RAISE EXCEPTION 'FAIL 2: unexpected refusal: %', _msg; END IF;
      RAISE NOTICE 'PASS 2: evidence outside the context refused';
    END;
    BEGIN
      PERFORM public.supervisory_outcome_evaluate(jsonb_build_object(
        'consequence_decision_id', _dec, 'conclusion', 'EFFECTIVE',
        'rationale', 'Verification: a conclusion without evidence must be refused.'));
      RAISE EXCEPTION 'FAIL 3: a conclusion without evidence was accepted';
    EXCEPTION WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS _msg = MESSAGE_TEXT;
      IF _msg NOT LIKE 'evidence_required%' THEN RAISE EXCEPTION 'FAIL 3: unexpected refusal: %', _msg; END IF;
      RAISE NOTICE 'PASS 3: conclusion without evidence refused';
    END;
  END IF;

  -- 4. a signed-out caller is refused the portfolio report
  PERFORM set_config('request.jwt.claims', '{}', true);
  PERFORM set_config('request.jwt.claim.sub', '', true);
  BEGIN
    PERFORM public.supervisory_portfolio_report('{}'::jsonb);
    RAISE EXCEPTION 'FAIL 4: portfolio report returned without a signed-in caller';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS _msg = MESSAGE_TEXT;
    IF _msg NOT LIKE 'not_authorized%' THEN RAISE EXCEPTION 'FAIL 4: unexpected refusal: %', _msg; END IF;
    RAISE NOTICE 'PASS 4: portfolio report refused without a signed-in caller';
  END;

  -- 5. final-closure rules are present in the routines the app calls
  IF position('supervisory_assessment_factor_excluded_internal' in pg_get_functiondef('public.supervisory_assessment_question_plan_state(uuid,uuid)'::regprocedure)) = 0 THEN
    RAISE EXCEPTION 'FAIL 5a: question scope does not follow the excluded risk factor'; END IF;
  IF position('evidence_required' in pg_get_functiondef('public.supervisory_assessment_fact_set(uuid,jsonb)'::regprocedure)) = 0 THEN
    RAISE EXCEPTION 'FAIL 5b: a sourced fact is accepted without evidence'; END IF;
  IF position('supervisory_assessment_submit_for_review' in pg_get_functiondef('public.supervisory_assessment_transition(uuid,text,text,text,date)'::regprocedure)) = 0 THEN
    RAISE EXCEPTION 'FAIL 5c: an AML/CFT submission can bypass the review round'; END IF;
  RAISE NOTICE 'PASS 5: applicability, fact provenance and review submission rules are in force';
END $$;
ROLLBACK;
