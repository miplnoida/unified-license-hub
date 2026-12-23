-- Module 19 (DEF-E3-267, G04): a switched-off module is refused by the server, not only hidden.
CREATE TABLE IF NOT EXISTS public.system_package_module (
  module_key text PRIMARY KEY,
  feature_key text NOT NULL,
  tier text NOT NULL CHECK (tier IN ('PACKAGE_A','PACKAGE_B','PACKAGE_C'))
);
ALTER TABLE public.system_package_module ENABLE ROW LEVEL SECURITY;
GRANT SELECT ON public.system_package_module TO authenticated;
GRANT ALL ON public.system_package_module TO service_role;
CREATE POLICY "Signed-in users read package modules" ON public.system_package_module FOR SELECT TO authenticated USING (true);

INSERT INTO public.system_package_module(module_key, feature_key, tier) VALUES
 ('registration_management','licensing','PACKAGE_A'),('application_management','licensing','PACKAGE_A'),('license_management','licensing','PACKAGE_A'),
 ('licensing','licensing','PACKAGE_A'),('fee_management','licensing','PACKAGE_A'),('licensee_management','licensing','PACKAGE_A'),
 ('entity_resolution','licensing','PACKAGE_A'),('entity_membership','licensing','PACKAGE_A'),('entity_structure','licensing','PACKAGE_A'),
 ('onboarding','licensing','PACKAGE_A'),('document_management','licensing','PACKAGE_A'),
 ('returns_management','returns','PACKAGE_A'),('compliance_management','returns','PACKAGE_A'),
 ('complaint_management','complaints','PACKAGE_A'),('complaint_type','complaints','PACKAGE_A'),
 ('report_management','reports','PACKAGE_A'),('executive_oversight','reports','PACKAGE_A'),
 ('fit_and_proper','fit_proper','PACKAGE_B'),('fit_and_proper_initiation','fit_proper','PACKAGE_B'),('fit_and_proper_screening','fit_proper','PACKAGE_B'),
 ('fit_and_proper_committee','fit_proper','PACKAGE_B'),('fit_and_proper_appeals','fit_proper','PACKAGE_B'),('fit_and_proper_conditions','fit_proper','PACKAGE_B'),
 ('fit_and_proper_determinations','fit_proper','PACKAGE_B'),('fit_and_proper_monitoring','fit_proper','PACKAGE_B'),
 ('prudential_supervision','prudential','PACKAGE_B'),('prudential_payment_systems','prudential','PACKAGE_B'),('supervisory_spine','prudential','PACKAGE_B'),
 ('inspection_management','prudential','PACKAGE_B'),('escalation_management','prudential','PACKAGE_B'),
 ('market_conduct','conduct','PACKAGE_B'),('market_conduct_investigation','conduct','PACKAGE_B'),('coordination','conduct','PACKAGE_B'),
 ('coordination_cases','conduct','PACKAGE_B'),('coordination_escalations','conduct','PACKAGE_B'),('coordination_flags','conduct','PACKAGE_B'),('coordination_messages','conduct','PACKAGE_B'),
 ('aml_supervision','aml','PACKAGE_C'),
 ('enforcement_management','enforcement','PACKAGE_C'),('license_appeals','enforcement','PACKAGE_C'),
 ('ai_management','ai','PACKAGE_C')
ON CONFLICT (module_key) DO NOTHING;

-- Scheduled jobs that belong to a switchable module.
CREATE TABLE IF NOT EXISTS public.system_package_job (
  job_key text PRIMARY KEY,
  module_key text NOT NULL REFERENCES public.system_package_module(module_key)
);
ALTER TABLE public.system_package_job ENABLE ROW LEVEL SECURITY;
GRANT ALL ON public.system_package_job TO service_role;
INSERT INTO public.system_package_job(job_key, module_key) VALUES
 ('fp-cycle-scheduler','fit_and_proper'),('fp-monitoring-sweep','fit_and_proper'),
 ('conduct-monitoring-review-reminder-sweep','market_conduct'),('conduct-supervision-loop-digest','market_conduct'),
 ('evaluate-conduct-monitoring','market_conduct'),('notify_overdue_conduct_actions','market_conduct'),
 ('notify_overdue_prudential_actions','prudential_supervision'),('notify_prudential_remediation_due','prudential_supervision'),
 ('complaint-rfi-reminder-sweep','complaint_management'),('complaint-escalation-sweep','complaint_management'),
 ('notify_overdue_complaint_investigations','complaint_management'),
 ('notify_returns_due','returns_management'),('overdue-returns-sweep','returns_management')
ON CONFLICT (job_key) DO NOTHING;

-- One rule: is this module part of what is switched on? Unlisted modules are platform core (always on);
-- a missing or unreadable package setting switches every listed module off.
CREATE OR REPLACE FUNCTION public.package_module_enabled(_module text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT COALESCE((
    SELECT CASE
      WHEN p.active_package IS NULL THEN false
      WHEN jsonb_typeof(p.module_overrides -> m.feature_key) = 'boolean' THEN (p.module_overrides ->> m.feature_key)::boolean
      ELSE COALESCE(array_position(ARRAY['PACKAGE_A','PACKAGE_B','PACKAGE_C'], p.active_package)
                 >= array_position(ARRAY['PACKAGE_A','PACKAGE_B','PACKAGE_C'], m.tier), false)
    END
    FROM public.system_package_module m
    LEFT JOIN public.system_subscription_package p ON p.id
    WHERE m.module_key = lower(regexp_replace(coalesce(_module,''), '\s+', '_', 'g'))
  ), true);
$$;
REVOKE ALL ON FUNCTION public.package_module_enabled(text) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.package_module_enabled(text) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.package_job_enabled(_job text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT COALESCE((SELECT public.package_module_enabled(j.module_key) FROM public.system_package_job j WHERE j.job_key = _job), true);
$$;
REVOKE ALL ON FUNCTION public.package_job_enabled(text) FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.package_job_enabled(text) TO service_role;

-- Permission checks refuse a switched-off module for everyone, Super Administrator included.
CREATE OR REPLACE FUNCTION public.has_permission(_user_id uuid, _module text, _action text)
 RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
BEGIN
  RETURN _user_id IS NOT NULL
     AND public.package_module_enabled(_module)
     AND (public.is_super_admin(_user_id) OR public.sec_has_permission(_user_id, _module, _action));
END;
$function$;

CREATE OR REPLACE FUNCTION public.sec_has_permission(p_user_id uuid, p_module text, p_action text)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT public.package_module_enabled(p_module) AND (
    EXISTS (
      SELECT 1 FROM public.sec_user_roles ur
      JOIN public.sec_roles r ON r.id = ur.role_id
      WHERE ur.user_id = p_user_id AND ur.status = 'active' AND r.is_break_glass
    )
    OR EXISTS (
      SELECT 1
      FROM public.sec_user_roles ur
      JOIN public.sec_roles r ON r.id = ur.role_id AND r.status = 'active'
      JOIN public.sec_role_permissions rp ON rp.role_id = r.id
      JOIN public.sec_permissions p ON p.id = rp.permission_id AND p.is_active
      JOIN public.sec_modules m ON m.id = p.module_id AND m.is_active
      WHERE ur.user_id = p_user_id
        AND ur.status = 'active'
        AND (ur.effective_from IS NULL OR ur.effective_from <= now())
        AND (ur.effective_until IS NULL OR ur.effective_until > now())
        AND m.key = lower(regexp_replace(coalesce(p_module,''), '\s+', '_', 'g'))
        AND p.key = lower(trim(coalesce(p_action,'')))
    ));
$function$;

CREATE OR REPLACE FUNCTION public.user_has_permission(_user_id uuid, _module text, _action text)
 RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE
  v_has_dynamic boolean;
  v_match boolean;
BEGIN
  IF _user_id IS NULL THEN
    RETURN false;
  END IF;
  IF NOT public.package_module_enabled(_module) THEN
    RETURN false;
  END IF;
  IF public.has_role(_user_id, 'super_admin'::app_role) THEN
    RETURN true;
  END IF;
  SELECT EXISTS (SELECT 1 FROM public.user_dynamic_roles WHERE user_id = _user_id) INTO v_has_dynamic;
  IF NOT v_has_dynamic THEN
    RETURN public.has_role(_user_id, 'admin'::app_role);
  END IF;
  SELECT EXISTS (
    SELECT 1
    FROM public.user_dynamic_roles udr
    JOIN public.role_permissions rp ON rp.role_id = udr.role_id
    JOIN public.permissions p ON p.id = rp.permission_id
    WHERE udr.user_id = _user_id
      AND lower(regexp_replace(coalesce(p.module,''), '\s+', '_', 'g')) = lower(regexp_replace(coalesce(_module,''), '\s+', '_', 'g'))
      AND lower(coalesce(p.name,'')) = lower(coalesce(_action,''))
  ) INTO v_match;
  RETURN v_match;
END;
$function$;

CREATE OR REPLACE FUNCTION public.has_any_permission(_user_id uuid, _keys text[])
 RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE
  k text;
  parts text[];
BEGIN
  IF _user_id IS NULL OR _keys IS NULL OR array_length(_keys, 1) IS NULL THEN
    RETURN false;
  END IF;
  FOREACH k IN ARRAY _keys LOOP
    parts := string_to_array(k, '.');
    IF array_length(parts, 1) = 2
       AND public.has_permission(_user_id, parts[1], parts[2]) THEN
      RETURN true;
    END IF;
  END LOOP;
  RETURN false;
END;
$function$;

-- The permission list the screens read follows the same rule.
CREATE OR REPLACE FUNCTION public.sec_user_permissions(p_user_id uuid)
 RETURNS TABLE(module_key text, action_key text) LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT DISTINCT m.key, p.key
  FROM public.sec_user_roles ur
  JOIN public.sec_roles r ON r.id = ur.role_id AND r.status = 'active'
  JOIN public.sec_role_permissions rp ON rp.role_id = r.id
  JOIN public.sec_permissions p ON p.id = rp.permission_id AND p.is_active
  JOIN public.sec_modules m ON m.id = p.module_id AND m.is_active
  WHERE ur.user_id = p_user_id
    AND ur.status = 'active'
    AND (ur.effective_from IS NULL OR ur.effective_from <= now())
    AND (ur.effective_until IS NULL OR ur.effective_until > now())
    AND public.package_module_enabled(m.key);
$function$;

-- Scheduled jobs of a switched-off module do not start.
CREATE OR REPLACE FUNCTION public.notification_worker_kick(_function_name text)
 RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public', 'extensions'
AS $function$
DECLARE
  v_token text;
  v_req bigint;
BEGIN
  IF NOT public.package_job_enabled(_function_name) THEN
    RAISE LOG 'notification_worker_kick(%): skipped, module switched off', _function_name;
    RETURN NULL;
  END IF;
  v_token := public.issue_worker_token(_function_name);
  SELECT net.http_post(
    url := 'https://sndfttzqmbkmkcnrvpfn.supabase.co/functions/v1/' || _function_name,
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-worker-token', v_token),
    body := jsonb_build_object('triggered_by', 'cron', 'at', now())
  ) INTO v_req;
  RETURN v_req;
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'notification_worker_kick(%) failed: %', _function_name, SQLERRM;
  RETURN NULL;
END; $function$;

CREATE OR REPLACE FUNCTION public.notify_overdue_conduct_actions()
 RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE r record; n integer := 0;
BEGIN
  IF NOT public.package_job_enabled('notify_overdue_conduct_actions') THEN RETURN 0; END IF;
  FOR r IN
    SELECT * FROM public.conduct_actions
    WHERE due_date IS NOT NULL AND due_date < current_date
      AND coalesce(status,'open') NOT IN ('completed','waived','closed','cancelled')
  LOOP
    PERFORM public.notification_enqueue_event('conduct_action_overdue', 'conduct_action', r.id,
      jsonb_build_object('action_id', r.id, 'title', r.title, 'due_date', r.due_date,
        'days_overdue', (current_date - r.due_date),
        'assigned_to', r.assigned_to, 'record_assignee_id', r.assigned_to,
        'entity_id', r.entity_id, 'licensee_id', r.entity_id, 'action_type', r.action_type,
        'cta_url', '/conduct/actions/' || r.id, 'cta_label', 'Open action'),
      NULL, NULL, current_date::text);
    n := n + 1;
  END LOOP;
  RETURN n;
END $function$;

CREATE OR REPLACE FUNCTION public.notify_prudential_remediation_due()
 RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE r record; n integer := 0;
BEGIN
  IF NOT public.package_job_enabled('notify_prudential_remediation_due') THEN RETURN 0; END IF;
  FOR r IN
    SELECT * FROM public.prudential_actions
    WHERE due_date IS NOT NULL
      AND due_date <= (current_date + 3)
      AND coalesce(status,'open') NOT IN ('completed','cancelled','waived','closed')
  LOOP
    PERFORM public.notification_enqueue_event('prudential.remediation_due', 'prudential_action', r.id,
      jsonb_build_object('action_id', r.id, 'entity_id', r.entity_id, 'licensee_id', r.entity_id,
        'owner_id', r.assigned_to, 'title', r.title, 'due_date', r.due_date, 'severity', r.severity,
        'cta_url', '/prudential/actions/' || r.id, 'cta_label', 'Open action'),
      NULL, NULL, current_date::text);
    n := n + 1;
  END LOOP;
  RETURN n;
END $function$;

CREATE OR REPLACE FUNCTION public.notify_overdue_prudential_actions()
 RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE r record; n integer := 0; v_today date := public.returns_local_today();
        v_days integer; v_stage integer; v_new uuid;
BEGIN
  IF NOT public.package_job_enabled('notify_overdue_prudential_actions') THEN RETURN 0; END IF;
  FOR r IN
    SELECT a.id, a.title, a.entity_id, a.due_date, a.assigned_to, a.severity
      FROM public.prudential_actions a
     WHERE a.due_date IS NOT NULL AND a.due_date < v_today
       AND lower(coalesce(a.status, '')) NOT IN ('completed', 'closed', 'waived', 'cancelled', 'awaiting_review')
       AND coalesce(a.review_status, '') <> 'awaiting_review'
  LOOP
    v_days := v_today - r.due_date;
    v_stage := CASE WHEN v_days >= 30 THEN 30 WHEN v_days >= 14 THEN 14 WHEN v_days >= 7 THEN 7 ELSE 1 END;
    IF EXISTS (SELECT 1 FROM public.prudential_action_reminders m
                WHERE m.action_id = r.id AND m.due_date = r.due_date AND m.stage >= v_stage) THEN
      CONTINUE;
    END IF;
    v_new := NULL;
    INSERT INTO public.prudential_action_reminders(action_id, due_date, stage, days_late)
    VALUES (r.id, r.due_date, v_stage, v_days)
    ON CONFLICT (action_id, due_date, stage) DO NOTHING
    RETURNING id INTO v_new;
    IF v_new IS NULL THEN
      CONTINUE;
    END IF;
    PERFORM public.notif_enqueue(
      'prudential_action_overdue', 'prudential_action', r.id, r.title, '/prudential/actions',
      jsonb_build_object('action_title', r.title, 'entity_id', r.entity_id,
                         'due_date', r.due_date, 'assigned_to', r.assigned_to,
                         'severity', r.severity,
                         'days_overdue', v_days,
                         'reminder_stage', v_stage),
      'overdue:d' || v_stage::text, r.due_date::text
    );
    n := n + 1;
  END LOOP;
  RETURN n;
END;
$function$;

-- DEF-E3-269 (owner decision 23 Dec): licence expiry rules are for signed-in users only.
DROP POLICY IF EXISTS "Public read non-sensitive site_settings" ON public.site_settings;
CREATE POLICY "Signed-out read public site_settings" ON public.site_settings FOR SELECT TO anon
  USING (key NOT IN ('email_sms_settings','license_expiry'));
CREATE POLICY "Signed-in read non-sensitive site_settings" ON public.site_settings FOR SELECT TO authenticated
  USING (key <> 'email_sms_settings');

-- DEF-E3-268: an unknown work item or job answers "not found" (404), not a server error.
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
    RAISE EXCEPTION 'not_found: this work item is not open or is outside your access' USING ERRCODE = 'PT404';
  END IF;

  _manager := public.has_any_permission(_uid, ARRAY[
      'supervisory_spine.edit','supervisory_spine.assign','aml_supervision.assessment_manage',
      'aml_supervision.remediation_manage','prudential_supervision.manage_remediation',
      'market_conduct.approve','inspection_management.edit']);

  IF NOT _manager THEN
    -- Without a working right: only pass on an item that is already yours. Never AML/CFT, never a team.
    IF COALESCE(_item.domain_code,'') = 'AML_CFT'
       OR _assigned_team IS NOT NULL
       OR _assigned_to IS NULL
       OR _assigned_to = _uid
       OR _item.effective_owner_id IS DISTINCT FROM _uid THEN
      RAISE EXCEPTION 'not_authorized: you can pass on your own work; taking or assigning other work needs a supervisory right'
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
    RAISE EXCEPTION 'not_found: this work item is not open or is outside your access' USING ERRCODE = 'PT404';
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

CREATE OR REPLACE FUNCTION public.licensing_provisioning_replay(_id uuid, _justification text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v public.licensing_provisioning_outbox;
BEGIN
  PERFORM public.integration_retry_assert_operator();
  IF length(btrim(coalesce(_justification,''))) < 5 THEN
    RAISE EXCEPTION 'justification_required' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO v FROM public.licensing_provisioning_outbox WHERE id = _id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'provisioning_task_not_found' USING ERRCODE = 'PT404';
  END IF;
  IF v.status NOT IN ('dead_letter','failed') THEN
    RAISE EXCEPTION 'provisioning_task_not_replayable' USING ERRCODE = '22023';
  END IF;

  UPDATE public.licensing_provisioning_outbox
     SET status = 'pending', attempts = 0, next_attempt_at = now(),
         replay_count = replay_count + 1, replayed_at = now(), replayed_by = auth.uid(),
         replay_note = btrim(_justification), updated_at = now()
   WHERE id = _id;

  PERFORM public.log_compliance_audit(
    'OVERRIDE'::public.compliance_audit_action, 'licensing_provisioning_outbox', _id::text,
    jsonb_build_object('status', v.status, 'attempts', v.attempts, 'last_error', v.last_error),
    jsonb_build_object('status', 'pending', 'attempts', 0), btrim(_justification), NULL, NULL,
    jsonb_build_object('event','licensing.provisioning.replayed','task_key', v.task_key,
                       'application_id', v.application_id));
  RETURN jsonb_build_object('id', _id, 'status', 'pending');
END; $function$;