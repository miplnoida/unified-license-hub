-- Behaviour test for migration 0102 (rolled back). Permission and audit routines stubbed.
CREATE OR REPLACE FUNCTION public.enforce_permission(_module text, _action text) RETURNS void LANGUAGE sql AS $$ SELECT $$;
CREATE OR REPLACE FUNCTION public.can_manage_prudential_config(_user uuid) RETURNS boolean LANGUAGE sql AS $$ SELECT true $$;
CREATE OR REPLACE FUNCTION public.is_super_admin(_user_id uuid) RETURNS boolean LANGUAGE sql AS $$ SELECT false $$;
DROP FUNCTION IF EXISTS public.prudential_audit_event(text, text, uuid, jsonb, jsonb, jsonb, text, public.compliance_audit_action);
CREATE FUNCTION public.prudential_audit_event(_action text, _entity_type text, _entity_id uuid, _before jsonb DEFAULT NULL,
  _after jsonb DEFAULT NULL, _context jsonb DEFAULT '{}'::jsonb, _justification text DEFAULT NULL,
  _compliance_action public.compliance_audit_action DEFAULT 'WORKFLOW_TRANSITION') RETURNS void LANGUAGE sql AS 'SELECT';

DO $$
DECLARE maker uuid := gen_random_uuid(); checker uuid := gen_random_uuid(); t public.prudential_thresholds; n int;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', maker::text, true);
  t := public.prudential_threshold_save(jsonb_build_object('metric_key','T_LCR','label','LCR minimum','comparator','>=',
         'warn_value',110,'breach_value',100,'sector_id',gen_random_uuid()), NULL, 'create');
  IF t.is_active THEN RAISE EXCEPTION 'new threshold active before publication'; END IF;

  BEGIN
    PERFORM public.publish_prudential_threshold(t.id, CURRENT_DATE);
    RAISE EXCEPTION 'maker published own change';
  EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'maker publish refused';
  END;
  PERFORM set_config('request.jwt.claim.sub', checker::text, true);
  BEGIN
    PERFORM public.publish_prudential_threshold(t.id, CURRENT_DATE - 10);
    RAISE EXCEPTION 'backdated publication accepted';
  EXCEPTION WHEN invalid_parameter_value THEN RAISE NOTICE 'backdating refused';
  END;
  PERFORM public.publish_prudential_threshold(t.id, CURRENT_DATE);
  IF NOT (SELECT is_active FROM public.prudential_thresholds WHERE id = t.id) THEN RAISE EXCEPTION 'not activated'; END IF;

  -- Maker edits: no new version until published; sector can be cleared back to global.
  PERFORM set_config('request.jwt.claim.sub', maker::text, true);
  SELECT count(*) INTO n FROM public.prudential_threshold_versions WHERE threshold_id = t.id;
  t := public.prudential_threshold_save(jsonb_build_object('breach_value', 95, 'sector_id', ''), t.id, 'edit');
  IF (SELECT count(*) FROM public.prudential_threshold_versions WHERE threshold_id = t.id) <> n THEN
    RAISE EXCEPTION 'edit created a version without publication';
  END IF;
  IF t.sector_id IS NOT NULL THEN RAISE EXCEPTION 'sector not cleared'; END IF;
  RAISE NOTICE 'ALL 0102 CHECKS PASSED';
END $$;
