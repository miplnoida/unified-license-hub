-- Behaviour test for migration 0093 (rolled back). Scope check stubbed to "allowed".
CREATE OR REPLACE FUNCTION public.prudential_enforce(_action text, _entity_id uuid DEFAULT NULL) RETURNS void LANGUAGE sql AS $$ SELECT $$;
CREATE OR REPLACE FUNCTION public.is_super_admin(_user_id uuid) RETURNS boolean LANGUAGE sql AS $$ SELECT false $$;

DO $$
DECLARE issuer uuid := gen_random_uuid(); closer uuid := gen_random_uuid(); ent uuid := gen_random_uuid();
        act uuid := gen_random_uuid(); r jsonb;
BEGIN
  INSERT INTO public.prudential_actions(id, entity_id, source_type, action_type, title, severity, status,
      action_reference, evidence_required, progress_percent, breach_after_days, review_status, created_by)
  VALUES (act, ent, 'manual', 'remediation', 'Fix capital', 'high', 'open', 'PA-T-1', true, 0, 7, 'not_required', issuer);

  -- Issuer cannot close.
  PERFORM set_config('request.jwt.claim.sub', issuer::text, true);
  r := public.close_prudential_action(act, 'completed', 'Remediation finished as agreed');
  IF r->>'code' <> 'FORBIDDEN' THEN RAISE EXCEPTION 'issuer closed own action: %', r; END IF;

  -- Another officer cannot complete without an accepted review of the latest response.
  PERFORM set_config('request.jwt.claim.sub', closer::text, true);
  r := public.close_prudential_action(act, 'completed', 'Remediation finished as agreed');
  IF r ? 'ok' THEN RAISE EXCEPTION 'completed without accepted evidence'; END IF;

  INSERT INTO public.prudential_action_responses(action_id, kind, narrative, submitted_by, created_at)
  VALUES (act, 'entity_response', 'Evidence attached', gen_random_uuid(), now() - interval '2 hours');
  r := public.review_prudential_action_response(act, 'rejected', 'Evidence incomplete, resubmit please');
  IF NOT (r ? 'ok') THEN RAISE EXCEPTION 'review failed: %', r; END IF;
  r := public.review_prudential_action_response(act, 'accepted', 'Second review of the same response');
  IF r ? 'ok' THEN RAISE EXCEPTION 'same response reviewed twice'; END IF;

  INSERT INTO public.prudential_action_responses(action_id, kind, narrative, submitted_by, created_at)
  VALUES (act, 'entity_response', 'Complete evidence', gen_random_uuid(), now() + interval '1 second');
  r := public.review_prudential_action_response(act, 'accepted', 'Evidence verified and sufficient');
  IF NOT (r ? 'ok') OR (SELECT status FROM public.prudential_actions WHERE id = act) <> 'completed' THEN
    RAISE EXCEPTION 'accepted review did not complete the action: %', r;
  END IF;

  r := public.close_prudential_action(act, 'cancelled', 'Cancel after completion attempt');
  IF r ? 'ok' THEN RAISE EXCEPTION 'closed action was re-closed'; END IF;
  RAISE NOTICE 'ALL 0093 CHECKS PASSED';
END $$;
