-- Behaviour test for migration 0097 (rolled back). Permissions and notifications stubbed.
CREATE OR REPLACE FUNCTION public.can_act_on_payment_oversight(_user_id uuid, _action text) RETURNS boolean LANGUAGE sql AS $$ SELECT true $$;
CREATE OR REPLACE FUNCTION public.is_super_admin(_user_id uuid) RETURNS boolean LANGUAGE sql AS $$ SELECT false $$;
DROP FUNCTION IF EXISTS public.notification_enqueue_event(text, text, uuid, jsonb, text, uuid, text);
CREATE FUNCTION public.notification_enqueue_event(_event_key text, _entity_type text DEFAULT NULL, _entity_id uuid DEFAULT NULL,
  _payload jsonb DEFAULT '{}'::jsonb, _idempotency_suffix text DEFAULT NULL, _correlation_id uuid DEFAULT NULL, _reminder_window text DEFAULT NULL)
RETURNS uuid LANGUAGE sql AS $$ SELECT NULL::uuid $$;

DO $$
DECLARE maker uuid := gen_random_uuid(); checker uuid := gen_random_uuid(); ent uuid := gen_random_uuid();
        op uuid := gen_random_uuid(); a uuid := gen_random_uuid(); r jsonb;
BEGIN
  INSERT INTO public.licensees(id, name) VALUES (ent, 'Switch Ltd');
  INSERT INTO public.payment_system_operators(id, reference, operator_name, entity_id) VALUES (op, 'PSO-T-1', 'Switch', ent);
  INSERT INTO public.pfmi_assessments(id, reference, operator_id, assessment_year) VALUES (a, 'PFMI-T-1', op, 2026);
  INSERT INTO public.pfmi_assessment_principles(assessment_id, principle_number, regulatory_score)
  VALUES (a, 1, 'observed'), (a, 2, 'partly_observed'), (a, 3, 'not_observed'), (a, 4, 'not_applicable');

  PERFORM set_config('request.jwt.claim.sub', maker::text, false);
  r := public.pfmi_complete_assessment(a, 'Summary');
  IF r->>'status' <> 'pending_approval' THEN RAISE EXCEPTION 'not submitted: %', r; END IF;
  IF (SELECT pfmi_compliance_level FROM public.payment_system_operators WHERE id = op) IS NOT NULL THEN
    RAISE EXCEPTION 'operator level set before approval';
  END IF;
  BEGIN
    PERFORM public.pfmi_save_principle(a, 1, NULL, 'not_observed', NULL, NULL);
    RAISE EXCEPTION 'edited while awaiting approval';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> 'assessment_not_editable' THEN RAISE; END IF;
  END;
  BEGIN
    PERFORM public.pfmi_decide_assessment(a, 'approve');
    RAISE EXCEPTION 'submitter approved own assessment';
  EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'self-approval refused';
  END;
END $$;

DO $$
DECLARE checker uuid := gen_random_uuid(); a uuid; r jsonb;
BEGIN
  SELECT id INTO a FROM public.pfmi_assessments WHERE reference = 'PFMI-T-1';
  PERFORM set_config('request.jwt.claim.sub', checker::text, false);
  r := public.pfmi_decide_assessment(a, 'approve');
  IF r->>'overall_rating' <> 'not_observed' OR (r->>'actions_opened')::int <> 2 THEN RAISE EXCEPTION 'approval result %', r; END IF;
  IF (SELECT count(*) FROM public.prudential_actions WHERE source_type = 'pfmi_principle') <> 2 THEN RAISE EXCEPTION 'actions missing'; END IF;
  IF (SELECT pfmi_compliance_level FROM public.payment_system_operators o JOIN public.pfmi_assessments x ON x.operator_id = o.id WHERE x.id = a)
     <> 'not_observed' THEN RAISE EXCEPTION 'operator level not set'; END IF;
  RAISE NOTICE 'ALL 0097 CHECKS PASSED';
END $$;
