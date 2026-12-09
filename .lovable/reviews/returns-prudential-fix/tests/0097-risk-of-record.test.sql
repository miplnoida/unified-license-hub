-- Behaviour test for migration 0097 (rolled back). Scope and audit are stubbed.
CREATE OR REPLACE FUNCTION public.prudential_enforce(_action text, _entity_id uuid DEFAULT NULL) RETURNS void LANGUAGE sql AS $$ SELECT $$;
CREATE OR REPLACE FUNCTION public.is_super_admin(_user_id uuid) RETURNS boolean LANGUAGE sql AS $$ SELECT false $$;
DROP FUNCTION IF EXISTS public.prudential_audit_event(text, text, uuid, jsonb, jsonb, jsonb, text, public.compliance_audit_action);
CREATE FUNCTION public.prudential_audit_event(_action text, _entity_type text, _entity_id uuid, _before jsonb DEFAULT NULL, _after jsonb DEFAULT NULL, _context jsonb DEFAULT '{}'::jsonb, _justification text DEFAULT NULL, _compliance_action public.compliance_audit_action DEFAULT 'WORKFLOW_TRANSITION')
RETURNS void LANGUAGE sql AS 'SELECT';

DO $$
DECLARE author uuid := gen_random_uuid(); reviewer uuid := gen_random_uuid(); approver uuid := gen_random_uuid();
        ent uuid := gen_random_uuid(); a1 public.prudential_assessments; a2 public.prudential_assessments; n int;
        other_ver uuid := gen_random_uuid(); other_fil uuid := gen_random_uuid();
BEGIN
  INSERT INTO public.licensees(id, name) VALUES (ent, 'Test Bank');
  PERFORM set_config('request.jwt.claim.sub', author::text, true);

  -- PRU-07: another institution's filing cannot be bound.
  INSERT INTO public.return_filings(id, filing_reference, entity_id, entity_reporting_obligation_id, reporting_period_id, return_definition_id, status)
  VALUES (other_fil, 'RF-O', gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), 'ACCEPTED');
  BEGIN
    PERFORM public.prudential_assessment_create(ent, '2026-07-01', '2026-09-30', other_fil, NULL, '{}', 'Assessment rationale text', '{"forged":1}', '1');
    RAISE EXCEPTION 'foreign filing accepted';
  EXCEPTION WHEN invalid_parameter_value THEN RAISE NOTICE 'foreign filing refused';
  END;

  a1 := public.prudential_assessment_create(ent, '2026-07-01', '2026-09-30', NULL, NULL, '{}', 'Assessment rationale text', '{"forged":1}', '1');
  IF a1.auto_suggested_rating IS NOT NULL OR a1.signal_snapshot ? 'forged' THEN RAISE EXCEPTION 'browser suggestion stored'; END IF;
  UPDATE public.prudential_assessments SET overall_rating = '3' WHERE id = a1.id;
  a1 := public.prudential_assessment_transition(a1.id, 'submitted', NULL);

  BEGIN
    PERFORM public.prudential_assessment_transition(a1.id, 'reviewed', NULL);
    RAISE EXCEPTION 'author reviewed own assessment';
  EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'author review refused';
  END;
  PERFORM set_config('request.jwt.claim.sub', reviewer::text, true);
  BEGIN
    PERFORM public.prudential_assessment_transition(a1.id, 'approved', 'Approve straight from submitted');
    RAISE EXCEPTION 'approved without review';
  EXCEPTION WHEN object_not_in_prerequisite_state THEN RAISE NOTICE 'approval before review refused';
  END;
  a1 := public.prudential_assessment_transition(a1.id, 'reviewed', NULL);
  BEGIN
    PERFORM public.prudential_assessment_transition(a1.id, 'approved', 'Reviewer approving as well');
    RAISE EXCEPTION 'reviewer approved';
  EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'reviewer approval refused';
  END;
  PERFORM set_config('request.jwt.claim.sub', approver::text, true);
  a1 := public.prudential_assessment_transition(a1.id, 'approved', 'Approved after independent review');

  SELECT count(*) INTO n FROM public.prudential_risk_of_record WHERE entity_id = ent AND is_current AND overall_rating = '3';
  IF n <> 1 THEN RAISE EXCEPTION 'risk of record not published'; END IF;

  -- A later approval supersedes it.
  PERFORM set_config('request.jwt.claim.sub', author::text, true);
  a2 := public.prudential_assessment_create(ent, '2026-10-01', '2026-12-31', NULL, NULL, '{}', 'Second assessment text', '{}', NULL);
  UPDATE public.prudential_assessments SET overall_rating = '2', status = 'reviewed', reviewed_by = reviewer WHERE id = a2.id;
  PERFORM set_config('request.jwt.claim.sub', approver::text, true);
  a2 := public.prudential_assessment_transition(a2.id, 'approved', 'Approved after independent review');
  SELECT count(*) INTO n FROM public.prudential_risk_of_record WHERE entity_id = ent;
  IF n <> 2 OR (SELECT overall_rating FROM public.prudential_risk_of_record WHERE entity_id = ent AND is_current) <> '2' THEN
    RAISE EXCEPTION 'supersession wrong';
  END IF;
  RAISE NOTICE 'ALL 0097 CHECKS PASSED';
END $$;
