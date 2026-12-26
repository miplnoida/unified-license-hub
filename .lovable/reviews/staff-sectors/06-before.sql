CREATE OR REPLACE FUNCTION public.application_read_all(_user uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF _user IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;
 IF EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=(SELECT id FROM public.regulatory_functions WHERE module_key='license_management'))) THEN RETURN false; END IF;
  IF public.has_permission(_user, 'application_management', 'view_all_entities') THEN RETURN true; END IF;
  RETURN public.has_permission(_user, 'application_management', 'view') AND NOT public.has_external_role(_user);
END;
$function$
;
CREATE OR REPLACE FUNCTION public.application_within_responsibility(_user uuid, _application_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE a public.applications; sec uuid; sub uuid; reg uuid; fn uuid; ent uuid;
BEGIN
 IF _user IS NULL THEN RETURN false; END IF;
 IF public.is_super_admin(_user) THEN RETURN true; END IF;
 IF NOT public.is_internal_staff(_user) OR public.has_external_role(_user) THEN RETURN true; END IF;
 SELECT * INTO a FROM public.applications WHERE id=_application_id;
 IF a.id IS NULL THEN RETURN false; END IF;
 IF a.applicant_id=_user THEN RETURN true; END IF;
 fn:=(SELECT id FROM public.regulatory_functions WHERE module_key='license_management' AND status='active');
 IF fn IS NULL THEN RETURN false; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=fn)) THEN RETURN true; END IF;
 SELECT COALESCE(public.safe_uuid(a.data->>'sector_id'),lic.sector_id,l.sector_id),COALESCE(public.safe_uuid(a.data->>'sub_sector_id'),lic.sub_sector_id,l.sub_sector_id),COALESCE(a.regulator_id,lic.regulator_id),COALESCE(a.entity_id,l.id) INTO sec,sub,reg,ent FROM public.applications x LEFT JOIN public.licenses lic ON lic.application_id=x.id LEFT JOIN public.licensees l ON l.id=public.entity_for_license(lic.id) WHERE x.id=a.id ORDER BY lic.created_at DESC NULLS LAST,lic.id LIMIT 1;
 IF reg IS NULL AND sec IS NOT NULL THEN SELECT regulator_id INTO reg FROM public.sectors WHERE id=sec; END IF;
 IF reg IS NULL THEN RETURN false; END IF;
 IF sec IS NULL AND NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user AND p.status='active' AND p.coverage_mode='all' AND p.effective_from<=now() AND (p.effective_to IS NULL OR p.effective_to>now()) AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=fn) AND p.regulator_id=reg) THEN RETURN false; END IF;
 RETURN public.staff_portfolio_allows(_user,reg,fn,sec,sub,ent);
END $function$
;
CREATE OR REPLACE FUNCTION public.can_access_review_entity(_user_id uuid, _entity_type text, _entity_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _step uuid;
  _ok boolean;
BEGIN
  IF _user_id IS NULL OR _entity_id IS NULL THEN
    RETURN false;
  END IF;

  IF public.is_collab_admin(_user_id) THEN
    RETURN true;
  END IF;

  IF _entity_type = 'application' THEN
    SELECT true INTO _ok FROM public.applications WHERE id = _entity_id AND applicant_id = _user_id;
    IF _ok THEN RETURN true; END IF;
  ELSIF _entity_type = 'registration' THEN
    SELECT true INTO _ok FROM public.registrations WHERE id = _entity_id AND user_id = _user_id;
    IF _ok THEN RETURN true; END IF;
  ELSIF _entity_type = 'complaint' THEN
    SELECT true INTO _ok FROM public.complaints WHERE id = _entity_id AND complainant_id = _user_id;
    IF _ok THEN RETURN true; END IF;
  ELSIF _entity_type = 'return' THEN
    SELECT true INTO _ok FROM public.returns_filed r
      WHERE r.id = _entity_id
        AND ((r.created_by = _user_id AND NOT public.has_external_role(_user_id))
             OR EXISTS (SELECT 1 FROM public.entity_user_access eua
                         WHERE (eua.entity_id = r.entity_id AND eua.user_id = _user_id) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)));
    IF _ok THEN RETURN true; END IF;
  END IF;

  SELECT ctx.step_id INTO _step
    FROM public.current_workflow_step_for(_entity_type, _entity_id) ctx
   LIMIT 1;

  IF _step IS NULL THEN
    RETURN false;
  END IF;

  SELECT true INTO _ok
    FROM public.review_step_permissions rsp
    JOIN public.user_dynamic_roles udr ON udr.role_id = rsp.role_id
   WHERE rsp.step_id = _step
     AND udr.user_id = _user_id
     AND rsp.enabled = true
     AND rsp.can_view = true
   LIMIT 1;

  RETURN COALESCE(_ok, false);
END;
$function$
;
CREATE OR REPLACE FUNCTION public.can_read_examination(_user_id uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT
    public.is_super_admin(_user_id)
    OR public.has_permission(_user_id, 'inspection_management', 'view_all_entities')
    OR public.has_permission(_user_id, 'prudential_supervision', 'view_all_entities')
    OR (
      public.has_permission(_user_id, 'inspection_management', 'view')
      AND (_entity_id IS NULL
           OR public.user_has_entity_assignment(_user_id, _entity_id,
                public.regulatory_function_for_module('inspection_management')))
    )
    OR (
      public.has_permission(_user_id, 'prudential_supervision', 'view')
      AND (_entity_id IS NULL
           OR public.user_has_entity_assignment(_user_id, _entity_id,
                public.regulatory_function_for_module('prudential_supervision')))
    );
$function$
;
CREATE OR REPLACE FUNCTION public.can_read_workflow_instance(_user uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(_user)
      OR public.has_permission(_user,'workflow_management','view')
      OR public.has_permission(_user,'workflow_management','view_all')
      OR public.can_view_any_workflow_entity(_user)
      OR public.is_workflow_step_participant(_user)
      OR EXISTS (SELECT 1 FROM public.applications a WHERE a.id=_entity_id AND a.applicant_id=_user)
      OR EXISTS (SELECT 1 FROM public.registrations r WHERE r.id=_entity_id AND r.user_id=_user);
$function$
;
CREATE OR REPLACE FUNCTION public.can_view_application_legal_notes(_user_id uuid, _application_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_workflow_id uuid;
  v_step_id uuid;
BEGIN
  IF _user_id IS NULL OR _application_id IS NULL THEN
    RETURN false;
  END IF;

  -- super_admin / admin / legal reviewers
  IF public.has_role(_user_id, 'super_admin'::app_role)
     OR public.has_role(_user_id, 'admin'::app_role)
     OR public.is_legal_compliance_user(_user_id) THEN
    RETURN true;
  END IF;

  -- Internal user who can act on any step of the application's workflow
  SELECT wi.workflow_id INTO v_workflow_id
  FROM public.workflow_instances wi
  WHERE wi.entity_type = 'application'
    AND wi.entity_id = _application_id
  ORDER BY wi.created_at DESC
  LIMIT 1;

  IF v_workflow_id IS NULL THEN
    RETURN false;
  END IF;

  FOR v_step_id IN
    SELECT id FROM public.approval_steps WHERE workflow_id = v_workflow_id
  LOOP
    BEGIN
      IF ((public.user_can_act_on_workflow_step(_user_id, v_step_id))->>'can_act')::boolean THEN
        RETURN true;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      -- ignore evaluation errors, keep checking
      NULL;
    END;
  END LOOP;

  RETURN false;
END;
$function$
;
CREATE OR REPLACE FUNCTION public.can_view_communications(_object_type text, _object_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_licensee uuid;
  v_ok boolean := false;
BEGIN
  IF _object_id IS NULL OR v_uid IS NULL THEN
    RETURN false;
  END IF;

  IF public.is_super_admin(v_uid) THEN
    RETURN true;
  END IF;

  v_licensee := public.user_licensee_id(v_uid);

  CASE lower(COALESCE(_object_type, ''))
    WHEN 'application' THEN
      SELECT EXISTS (
        SELECT 1 FROM public.applications a
         WHERE a.id = _object_id
           AND (
             a.applicant_id = v_uid
             OR (v_licensee IS NOT NULL
                 AND a.id IN (SELECT public.application_ids_for_licensee(v_licensee)))
             OR public.has_permission(v_uid, 'licensing', 'view')
           )
      ) INTO v_ok;

    WHEN 'complaint' THEN
      SELECT EXISTS (
        SELECT 1 FROM public.complaints c
         WHERE c.id = _object_id
           AND (
             c.internal_created_by = v_uid
             OR (v_licensee IS NOT NULL AND c.licensee_id = v_licensee)
             OR public.has_complaint_perm(v_uid, 'view_all')
             OR public.has_complaint_perm(v_uid, 'triage')
           )
      ) INTO v_ok;

    WHEN 'fp_assessment' THEN
      SELECT EXISTS (
        SELECT 1 FROM public.fp_assessments f
         WHERE f.id = _object_id
           AND (public.has_permission(v_uid, 'fit_and_proper', 'view')
                OR public.has_permission(v_uid, 'licensing', 'view')
                OR (v_licensee IS NOT NULL AND f.licensee_id = v_licensee))
      ) INTO v_ok;

    WHEN 'prudential_action' THEN
      SELECT EXISTS (
        SELECT 1 FROM public.prudential_actions p
         WHERE p.id = _object_id
           AND public.has_permission(v_uid, 'prudential_supervision', 'view')
      ) INTO v_ok;

    WHEN 'conduct_investigation' THEN
      SELECT EXISTS (
        SELECT 1 FROM public.conduct_investigations i
         WHERE i.id = _object_id
           AND public.has_permission(v_uid, 'market_conduct', 'view')
      ) INTO v_ok;

    WHEN 'enforcement_action' THEN
      SELECT EXISTS (
        SELECT 1 FROM public.enforcement_actions e
         WHERE e.id = _object_id
           AND public.has_permission(v_uid, 'market_conduct', 'view')
      ) INTO v_ok;

    ELSE
      v_ok := false;
  END CASE;

  RETURN COALESCE(v_ok, false);
END $function$
;
CREATE OR REPLACE FUNCTION public.complaint_read_within_portfolio(_uid uuid, _regulator_id uuid, _licensee_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  fn uuid := public.regulatory_function_for_module('complaint_management');
  applicable boolean;
  regs uuid[];
BEGIN
  IF _uid IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_uid) THEN RETURN true; END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.staff_portfolios sp
    WHERE sp.user_id = _uid AND sp.status = 'active'
      AND sp.effective_from <= now()
      AND (sp.effective_to IS NULL OR sp.effective_to > now())
      AND (sp.regulatory_function_id IS NULL OR fn IS NULL OR sp.regulatory_function_id = fn)
  ) INTO applicable;

  IF applicable THEN
    RETURN public.staff_portfolio_allows(
      _uid, _regulator_id, fn,
      (SELECT l.sector_id FROM public.licensees l WHERE l.id = _licensee_id),
      (SELECT l.sub_sector_id FROM public.licensees l WHERE l.id = _licensee_id),
      _licensee_id);
  END IF;

  -- No applicable portfolio: home regulator, any current portfolio regulator,
  -- or regulators explicitly scoped on the role. No regulator means no reach.
  regs := public.sec_user_regulators(_uid)
          || COALESCE(ARRAY(
               SELECT x::uuid FROM jsonb_array_elements_text(
                 public.user_regulator_scope_for(_uid, 'complaint_management', 'view') -> 'regulators') x), '{}'::uuid[]);
  IF cardinality(regs) = 0 THEN RETURN false; END IF;
  RETURN _regulator_id IS NULL OR _regulator_id = ANY (regs);
END;
$function$
;
CREATE OR REPLACE FUNCTION public.correspondence_thread_visible(_thread_id uuid, _user_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.correspondence_threads t
    WHERE t.id = _thread_id
      AND (
        public.is_internal_staff(_user_id)
        OR (
          t.is_entity_facing = true
          AND (
            EXISTS (
              SELECT 1 FROM public.applications a
              WHERE a.id = t.source_id
                AND t.source_type = 'application'
                AND a.applicant_id = _user_id
            )
            OR (
              NOT EXISTS (
                SELECT 1 FROM public.pre_license_users u
                WHERE u.id = _user_id
                  AND public.user_licensee_id(_user_id) IS NULL
              )
              AND (
                (t.licensee_id IS NOT NULL AND t.licensee_id = public.user_licensee_id(_user_id))
                OR t.created_by = _user_id
              )
            )
          )
        )
      )
  );
$function$
;
CREATE OR REPLACE FUNCTION public.decision_gate_status(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_eval RECORD;
  v_blockers int := 0;
  v_open_rfi int := 0;
  v_paid numeric := 0;
  v_gates jsonb := '[]'::jsonb;
  v_blocking int := 0;
  v_fp jsonb;
BEGIN
  SELECT * INTO v_eval
  FROM public.sufficiency_evaluations
  WHERE application_id = _application_id
  ORDER BY evaluated_at DESC
  LIMIT 1;

  IF v_eval.id IS NOT NULL THEN
    SELECT count(*) INTO v_blockers
    FROM public.sufficiency_evaluation_results r
    WHERE r.evaluation_id = v_eval.id
      AND r.status = 'fail'
      AND r.severity = 'blocker'
      AND NOT EXISTS (SELECT 1 FROM public.sufficiency_overrides o WHERE o.evaluation_result_id = r.id);
  END IF;

  SELECT count(*) INTO v_open_rfi
  FROM public.application_rfis
  WHERE application_id = _application_id AND status = 'open';

  SELECT coalesce(sum(amount), 0) INTO v_paid
  FROM public.payments
  WHERE application_id = _application_id AND status IN ('paid','completed','verified','success');

  v_fp := public.application_fp_gate(_application_id);

  v_gates := v_gates || jsonb_build_object(
    'key', 'sufficiency_blockers',
    'label', 'Sufficiency blockers resolved or overridden',
    'blocking', true,
    'passed', (v_eval.id IS NOT NULL AND v_blockers = 0),
    'detail', CASE
      WHEN v_eval.id IS NULL THEN 'No sufficiency evaluation has been run'
      WHEN v_blockers > 0 THEN v_blockers || ' unresolved blocker(s)'
      ELSE 'All blockers cleared' END);

  v_gates := v_gates || jsonb_build_object(
    'key', 'open_rfis',
    'label', 'No open requests for information',
    'blocking', true,
    'passed', (v_open_rfi = 0),
    'detail', CASE WHEN v_open_rfi > 0 THEN v_open_rfi || ' open RFI(s)' ELSE 'None open' END);

  v_gates := v_gates || jsonb_build_object(
    'key', 'fit_and_proper',
    'label', 'Required fit & proper assessments determined',
    'blocking', true,
    'passed', NOT coalesce((v_fp->>'blocking')::boolean, false),
    'detail', CASE
      WHEN NOT coalesce((v_fp->>'required')::boolean, false) THEN 'No fit & proper assessment required'
      ELSE coalesce(v_fp->>'pending','0') || ' pending, ' || coalesce(v_fp->>'adverse','0') || ' adverse'
           || ' (' || coalesce(v_fp->>'linkage','none') || ' linkage)' END,
    'evidence', v_fp);

  v_gates := v_gates || jsonb_build_object(
    'key', 'payment',
    'label', 'Application fees settled',
    'blocking', false,
    'passed', (v_paid > 0),
    'detail', CASE WHEN v_paid > 0 THEN 'Settled amount ' || v_paid::text ELSE 'No settled payment recorded' END);

  SELECT count(*) INTO v_blocking
  FROM jsonb_array_elements(v_gates) g
  WHERE (g->>'blocking')::boolean AND NOT (g->>'passed')::boolean;

  RETURN jsonb_build_object(
    'application_id', _application_id,
    'ready', v_blocking = 0,
    'blocking_unmet', v_blocking,
    'evaluated_at', now(),
    'gates', v_gates);
END;
$function$
;
CREATE OR REPLACE FUNCTION public.fee_can_view_application_finance(_uid uuid, _application_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _uid IS NOT NULL AND (
    public.is_internal_staff_user(_uid)
    OR EXISTS (SELECT 1 FROM public.applications a
                WHERE a.id = _application_id AND a.applicant_id = _uid)
    OR public.external_can_access_application(_uid, _application_id, 'view')
  );
$function$
;
CREATE OR REPLACE FUNCTION public.fp_application_link_allowed(_user uuid, _application_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.applications a
     WHERE a.id = _application_id
       AND COALESCE(a.status,'') NOT IN ('approved','rejected','draft','cancelled','withdrawn')
       AND (public.is_super_admin(_user)
            OR public.can_read_application(_user, a.id)
            OR (public.has_permission(_user,'fit_and_proper_initiation','initiate_assessment')
                AND a.regulator_id IS NOT NULL
                AND a.regulator_id = ANY (public.sec_user_regulators(_user)))));
$function$
;
CREATE OR REPLACE FUNCTION public.fp_regulator_visible(_row_regulator_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(auth.uid())
      OR (_row_regulator_id IS NOT NULL
          AND _row_regulator_id = ANY(public.sec_user_regulators(auth.uid())));
$function$
;
CREATE OR REPLACE FUNCTION public.fp_staff_covers(_user uuid, _regulators uuid[], _any boolean DEFAULT false)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _user IS NOT NULL AND (
    public.is_super_admin(_user)
    OR (cardinality(COALESCE(_regulators,'{}'::uuid[])) > 0
        AND CASE WHEN _any THEN _regulators && public.sec_user_regulators(_user)
                 ELSE _regulators <@ public.sec_user_regulators(_user) END));
$function$
;
CREATE OR REPLACE FUNCTION public.license_related_cases(_license_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE uid uuid := auth.uid(); l record;
BEGIN
  IF uid IS NULL OR NOT public.is_internal_staff_user(uid) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE='42501'; END IF;
  SELECT * INTO l FROM public.licenses WHERE id = _license_id;
  IF l IS NULL THEN RAISE EXCEPTION 'LICENSE_NOT_FOUND' USING ERRCODE='22023'; END IF;

  RETURN jsonb_build_object(
    'originating_application', (
      SELECT jsonb_build_object('id', a.id, 'status', a.status, 'created_at', a.created_at,
                                'href', '/applications/' || a.id)
        FROM public.applications a WHERE a.id = l.application_id),
    'lifecycle_matters', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', m.id, 'matter_kind', m.matter_kind,
              'stage', m.stage, 'status', m.status, 'source_kind', m.source_kind,
              'created_at', m.created_at) ORDER BY m.created_at DESC), '[]'::jsonb)
        FROM public.license_lifecycle_matters m WHERE m.license_id = l.id),
    'conditions', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', c.id, 'status', c.status,
              'description', LEFT(COALESCE(c.description,''), 160)) ORDER BY c.created_at DESC), '[]'::jsonb)
        FROM public.license_conditions c WHERE c.license_id = l.id),
    'fp_roles', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', r.id, 'person_id', r.individual_id,
              'href', '/fpa/individuals/' || r.individual_id) ORDER BY r.created_at DESC), '[]'::jsonb)
        FROM public.fp_individual_roles r WHERE r.license_id = l.id),
    'fp_appeals', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', ap.id, 'status', ap.status) ORDER BY ap.created_at DESC), '[]'::jsonb)
        FROM public.fp_appeals ap WHERE ap.license_id = l.id),
    'supervisory_plans', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', sp.id, 'status', sp.status) ORDER BY sp.created_at DESC), '[]'::jsonb)
        FROM public.supervisory_plans sp WHERE sp.license_id = l.id),
    'enforcement', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', e.id, 'case_number', e.case_number,
              'status', e.status, 'href', '/enforcement/' || e.id) ORDER BY e.created_at DESC), '[]'::jsonb)
        FROM public.enforcement_actions e
       WHERE e.source_type = 'license' AND e.source_id = l.id),
    'decision_appeals', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', da.id, 'status', da.status) ORDER BY da.created_at DESC), '[]'::jsonb)
        FROM public.license_decision_appeals da
        JOIN public.license_decisions d ON d.id = da.decision_id
       WHERE d.license_id = l.id),
    'correspondence', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', t.id, 'subject', t.subject,
              'status', t.status, 'thread_type', t.thread_type, 'created_at', t.created_at,
              'href', '/correspondence/' || t.id) ORDER BY t.created_at DESC), '[]'::jsonb)
        FROM public.correspondence_threads t
       WHERE t.source_type = 'license' AND t.source_id = l.id));
END $function$
;
CREATE OR REPLACE FUNCTION public.my_work_queue(_limit integer DEFAULT 25)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_lim integer := LEAST(GREATEST(coalesce(_limit,25), 1), 100);
  v_items jsonb := '[]'::jsonb;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('error','Not authenticated','code','UNAUTHORIZED');
  END IF;

  -- Provider identities only ever see their own scoped work packages.
  IF NOT public.is_internal_staff(v_uid) THEN
    IF NOT public.is_provider_member(v_uid) THEN
      RETURN jsonb_build_object('items','[]'::jsonb,'counts','{}'::jsonb,
        'context','none','read_model','my_work_queue','is_authoritative_source',false);
    END IF;
    SELECT coalesce(jsonb_agg(x ORDER BY x->>'due_at' NULLS LAST),'[]'::jsonb) INTO v_items
      FROM (SELECT jsonb_build_object('source','provider_work_package','id', w.id,
                     'reference', w.reference, 'title', coalesce(t.name, w.subject_module),
                     'status', w.state, 'due_at', w.due_at,
                     'route', '/provider/work-packages/' || w.id) x
              FROM public.provider_work_packages w
              LEFT JOIN public.regulatory_service_tasks t ON t.id = w.service_task_id
             WHERE public.provider_can_access_work_package(v_uid, w.id)
             ORDER BY w.due_at NULLS LAST LIMIT v_lim) s;
    RETURN jsonb_build_object('items', v_items,
      'counts', jsonb_build_object('provider_work_packages', jsonb_array_length(v_items)),
      'context','provider','read_model','my_work_queue','is_authoritative_source',false);
  END IF;

  SELECT coalesce(jsonb_agg(x),'[]'::jsonb) INTO v_items FROM (
    SELECT jsonb_build_object('source','application','id', a.id, 'reference', a.application_number,
             'title', a.license_type, 'status', a.status, 'due_at', NULL,
             'priority', a.priority, 'route', '/licensing/applications/' || a.id) x,
           a.updated_at AS ord
      FROM public.applications a
     WHERE a.assigned_to = v_uid AND a.status NOT IN ('draft','approved','rejected','cancelled')
     ORDER BY a.updated_at DESC LIMIT v_lim
  ) s;

  v_items := v_items || (
    SELECT coalesce(jsonb_agg(x),'[]'::jsonb) FROM (
      SELECT jsonb_build_object('source','complaint','id', c.id, 'reference', c.complaint_number,
               'title', c.subject, 'status', c.status, 'due_at', c.sla_due_at,
               'priority', c.priority, 'route', '/complaints/' || c.id) x
        FROM public.complaints c
       WHERE c.investigator_id = v_uid AND c.closed_at IS NULL
       ORDER BY c.sla_due_at NULLS LAST LIMIT v_lim) s);

  v_items := v_items || (
    SELECT coalesce(jsonb_agg(x),'[]'::jsonb) FROM (
      SELECT jsonb_build_object('source','complaint_task','id', t.id, 'reference', NULL,
               'title', t.title, 'status', t.status, 'due_at', t.due_date,
               'priority', t.priority, 'route', '/complaints/' || t.complaint_id) x
        FROM public.complaint_investigation_tasks t
       WHERE t.owner_id = v_uid AND upper(t.status) NOT IN ('COMPLETED','CANCELLED')
       ORDER BY t.due_date NULLS LAST LIMIT v_lim) s);

  v_items := v_items || (
    SELECT coalesce(jsonb_agg(x),'[]'::jsonb) FROM (
      SELECT jsonb_build_object('source','conduct_attention','id', ai.id, 'reference', ai.reference,
               'title', ai.title, 'status', ai.status, 'due_at', ai.target_review_date,
               'priority', coalesce(ai.confirmed_priority, ai.calculated_priority),
               'route', '/conduct/attention/' || ai.id) x
        FROM public.conduct_attention_items ai
       WHERE ai.owner_id = v_uid AND ai.closed_at IS NULL
       ORDER BY ai.target_review_date NULLS LAST LIMIT v_lim) s);

  v_items := v_items || (
    SELECT coalesce(jsonb_agg(x),'[]'::jsonb) FROM (
      SELECT jsonb_build_object('source','conduct_intervention','id', iv.id, 'reference', iv.reference,
               'title', iv.title, 'status', iv.status, 'due_at', iv.planned_end,
               'priority', NULL, 'route', '/conduct/interventions/' || iv.id) x
        FROM public.conduct_interventions iv
       WHERE iv.owner_id = v_uid AND iv.completed_at IS NULL
       ORDER BY iv.planned_end NULLS LAST LIMIT v_lim) s);

  v_items := v_items || (
    SELECT coalesce(jsonb_agg(x),'[]'::jsonb) FROM (
      SELECT jsonb_build_object('source','provider_work_package','id', w.id, 'reference', w.reference,
               'title', 'Provider submission awaiting internal acceptance', 'status', w.state,
               'due_at', w.due_at, 'priority', NULL,
               'route', '/admin/people-access?provider_package=' || w.id) x
        FROM public.provider_work_packages w
       WHERE w.state IN ('SUBMITTED','INTERNAL_REVIEW')
       ORDER BY w.submitted_at DESC NULLS LAST LIMIT v_lim) s);

  RETURN jsonb_build_object(
    'items', v_items,
    'counts', (SELECT coalesce(jsonb_object_agg(src, n),'{}'::jsonb)
                 FROM (SELECT it->>'source' AS src, count(*) AS n
                         FROM jsonb_array_elements(v_items) it GROUP BY 1) c),
    'context','internal',
    'read_model','my_work_queue',
    'is_authoritative_source', false);
END;
$function$
;
CREATE OR REPLACE FUNCTION public.payment_finance_can_read(_uid uuid, _payment_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _uid IS NOT NULL
     AND public.has_permission(_uid, 'fee_management', 'verify_payment')
     AND EXISTS (
       SELECT 1
         FROM public.payments p
         LEFT JOIN public.applications a ON a.id = p.application_id
         LEFT JOIN public.enforcement_actions ea
                ON p.application_id IS NULL
               AND p.subject_type = 'enforcement_penalty'
               AND ea.id = p.subject_id
        WHERE p.id = _payment_id
          AND COALESCE(a.regulator_id, ea.penalty_regulator_id) IS NOT NULL
          AND public.sec_actor_covers_regulators(_uid, ARRAY[COALESCE(a.regulator_id, ea.penalty_regulator_id)])
     );
$function$
;
CREATE OR REPLACE FUNCTION public.sec_secure_document_readable(_name text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE uid uuid := auth.uid(); top text; owner uuid; fu record; dv record; fs record;
BEGIN
  IF uid IS NULL OR _name IS NULL THEN RETURN false; END IF;
  IF public.dms_storage_path_disposed(_name) THEN RETURN false; END IF;  -- disposed: closed to everyone
  -- File check: a held-back file is closed to everyone; a file still waiting for its check (or whose
  -- check failed) can be read only by the person who uploaded it.
  SELECT f.scan_status, f.is_quarantined, f.uploaded_by INTO fs
    FROM public.file_uploads f WHERE f.file_path = _name ORDER BY f.created_at DESC LIMIT 1;
  IF FOUND THEN
    IF fs.is_quarantined OR fs.scan_status IN ('suspicious','infected','quarantined') THEN RETURN false; END IF;
    IF fs.scan_status NOT IN ('clean','legacy_unverified') AND fs.uploaded_by IS DISTINCT FROM uid THEN RETURN false; END IF;
  END IF;
  -- A registered document: released by its check, visible to the caller, and download right or owner.
  IF split_part(_name, '/', 2) = 'dms-ingest' THEN
    SELECT v.id, v.group_id, g.owner_id INTO dv
      FROM public.document_versions v JOIN public.document_groups g ON g.id = v.group_id
     WHERE v.storage_path = _name LIMIT 1;
    IF FOUND THEN
      RETURN public.dms_version_scan_clean(dv.id) AND public.dms_can_view_document(dv.group_id)
         AND (public.is_super_admin(uid) OR dv.owner_id = uid
              OR public.has_permission(uid, 'document_management', 'download'));
    END IF;
  END IF;
  top := split_part(_name, '/', 1);
  IF public.is_super_admin(uid) THEN RETURN true; END IF;
  IF top = uid::text THEN RETURN true; END IF;                 -- uploader
  IF public.is_internal_staff(uid) THEN                        -- staff by module authority
    IF public.has_permission(uid,'licensee_management','view_all_entities')
        OR public.has_permission(uid,'audit_management','view')
        OR public.has_permission(uid,'application_management','view')
        OR public.has_permission(uid,'complaint_management','view')
        OR public.has_permission(uid,'returns_management','view') THEN
      RETURN true;
    END IF;
    -- Institution's answer to an examination information request: readable by staff who may read that examination.
    IF split_part(_name, '/', 3) = 'examination_data_request'
       AND split_part(_name, '/', 4) ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
      RETURN EXISTS (
        SELECT 1 FROM public.examination_data_requests r
        JOIN public.examinations e ON e.id = r.examination_id
        WHERE r.id = split_part(_name, '/', 4)::uuid
          AND public.can_read_examination_in_domain(uid, e.entity_id, e.domain_code));
    END IF;
    RETURN false;
  END IF;
  IF top = 'registrations' THEN RETURN false; END IF;          -- registrants: separate owner policy
  -- External: metadata authority first.
  SELECT entity_type, entity_id INTO fu FROM public.file_uploads WHERE file_path = _name LIMIT 1;
  IF FOUND AND fu.entity_type = 'application' AND fu.entity_id ~ '^[0-9a-f-]{36}$' THEN
    RETURN public.external_can_access_application(uid, fu.entity_id::uuid, 'can_view');
  END IF;
  -- External: same organisation as the uploader (canonical entity membership).
  IF top !~ '^[0-9a-f-]{36}$' THEN RETURN false; END IF;
  owner := top::uuid;
  RETURN EXISTS (SELECT 1 FROM public.external_user_entity_ids(uid) a
                 JOIN public.external_user_entity_ids(owner) b ON a = b);
END $function$
;
CREATE OR REPLACE FUNCTION public.second_factor_request_gate()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_path text;
BEGIN
  -- Observable marker that the gate ran for this request.
  PERFORM set_config('response.headers', '[{"X-Second-Factor-Gate": "on"}]', true);
  IF auth.uid() IS NULL THEN
    RETURN;  -- signed-out visitor or trusted backend credential
  END IF;
  IF public.auth_session_locked() THEN
    RAISE EXCEPTION 'ACCOUNT_LOCKED'
      USING ERRCODE = '42501', HINT = 'Sign-in for this account is temporarily locked.';
  END IF;
  IF public.second_factor_satisfied() THEN
    RETURN;
  END IF;
  v_path := COALESCE(current_setting('request.path', true), '');
  IF v_path IN ('/rpc/second_factor_satisfied', '/rpc/second_factor_revoke_current') THEN
    RETURN;
  END IF;
  RAISE EXCEPTION 'SECOND_FACTOR_REQUIRED'
    USING ERRCODE = '42501', HINT = 'Complete the sign-in code check for this session.';
END;
$function$
;
CREATE OR REPLACE FUNCTION public.staff_portfolio_allows(_user_id uuid, _regulator_id uuid, _function_id uuid, _sector_id uuid, _sub_sector_id uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE applicable boolean;
BEGIN
 IF _function_id=(SELECT id FROM public.regulatory_functions WHERE module_key='aml_supervision') THEN

  IF _user_id IS NULL THEN RETURN false; END IF;

  -- "applicable" = active, in-date, and either scoped to this regulatory
  -- function or deliberately function-neutral (regulatory_function_id IS NULL).
  SELECT EXISTS (
    SELECT 1 FROM public.staff_portfolios sp
    WHERE sp.user_id = _user_id AND sp.status = 'active'
      AND sp.effective_from <= now()
      AND (sp.effective_to IS NULL OR sp.effective_to > now())
      AND (sp.regulatory_function_id IS NULL
           OR _function_id IS NULL
           OR sp.regulatory_function_id = _function_id)
  ) INTO applicable;

  -- No applicable portfolio for this function: portfolios do not restrict.
  IF NOT applicable THEN RETURN true; END IF;

  RETURN EXISTS (
    SELECT 1 FROM public.staff_portfolios sp
    WHERE sp.user_id = _user_id AND sp.status = 'active'
      AND sp.effective_from <= now()
      AND (sp.effective_to IS NULL OR sp.effective_to > now())
      AND (sp.regulatory_function_id IS NULL
           OR _function_id IS NULL
           OR sp.regulatory_function_id = _function_id)
      AND (_regulator_id IS NULL OR sp.regulator_id = _regulator_id)
      AND (
        NOT EXISTS (SELECT 1 FROM public.staff_portfolio_scopes s WHERE s.portfolio_id = sp.id)
        OR EXISTS (
          SELECT 1 FROM public.staff_portfolio_scopes s
          WHERE s.portfolio_id = sp.id
            AND (
              (s.scope_kind = 'sector'     AND _sector_id     IS NOT NULL AND s.sector_id     = _sector_id)
              OR (s.scope_kind = 'sub_sector' AND _sub_sector_id IS NOT NULL AND s.sub_sector_id = _sub_sector_id)
              OR (s.scope_kind = 'entity'     AND _entity_id     IS NOT NULL AND s.entity_id     = _entity_id)
            )
        )
      )
  );

 END IF;
 IF _user_id IS NULL THEN RETURN false; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user_id AND (p.regulatory_function_id IS NULL OR _function_id IS NULL OR p.regulatory_function_id=_function_id)) THEN RETURN true; END IF;
 -- Future-only first responsibility keeps the legacy no-portfolio behaviour.
 IF NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user_id AND (p.regulatory_function_id IS NULL OR _function_id IS NULL OR p.regulatory_function_id=_function_id) AND (p.effective_from<=now() OR p.status<>'active')) THEN RETURN true; END IF;
 RETURN EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user_id AND p.status='active' AND p.effective_from<=now() AND (p.effective_to IS NULL OR p.effective_to>now()) AND (p.regulatory_function_id IS NULL OR _function_id IS NULL OR p.regulatory_function_id=_function_id) AND (_regulator_id IS NULL OR p.regulator_id=_regulator_id) AND (p.coverage_mode='all' OR EXISTS(SELECT 1 FROM public.staff_portfolio_scopes s WHERE s.portfolio_id=p.id AND s.ended_at IS NULL AND COALESCE(s.effective_from,p.effective_from)<=now() AND (COALESCE(s.effective_to,p.effective_to) IS NULL OR COALESCE(s.effective_to,p.effective_to)>now()) AND ((s.scope_kind='sector' AND s.sector_id=_sector_id) OR (s.scope_kind='sub_sector' AND s.sub_sector_id=_sub_sector_id) OR(s.scope_kind='entity' AND s.entity_id=_entity_id)))));
END $function$
;
CREATE OR REPLACE FUNCTION public.staff_portfolio_allows(_user_id uuid, _regulator_id uuid, _sector_id uuid, _sub_sector_id uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.staff_portfolio_allows(_user_id, _regulator_id, NULL::uuid, _sector_id, _sub_sector_id, _entity_id);
$function$
;
CREATE OR REPLACE FUNCTION public.staff_work_allocation_aml_legacy(_user_id uuid, _regulator_id uuid DEFAULT NULL::uuid, _regulatory_function_id uuid DEFAULT NULL::uuid, _entity_id uuid DEFAULT NULL::uuid, _sector_id uuid DEFAULT NULL::uuid, _sub_sector_id uuid DEFAULT NULL::uuid, _service_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_policy jsonb;
  v_mode text;
  v_named text;
  v_team boolean := false;
  v_portfolio boolean := false;
  v_named_owner boolean := false;
  v_reasons jsonb := '[]'::jsonb;
  v_allowed boolean := false;
BEGIN
  IF _user_id IS NULL OR NOT public.is_internal_staff(_user_id) THEN
    RETURN jsonb_build_object('can_take', false, 'reasons',
      jsonb_build_array('actor_not_internal_staff'));
  END IF;

  v_policy := public.resolve_work_allocation_policy(_regulator_id, _regulatory_function_id,
                                                    _sector_id, _sub_sector_id, _service_id);
  v_mode := v_policy->>'allocation_mode';
  v_named := v_policy->>'named_relationship_policy';

  -- Team coverage via the officer's active team memberships and team mandates.
  SELECT EXISTS (
    SELECT 1
      FROM public.regulatory_team_members m
      JOIN public.regulatory_teams t ON t.id = m.team_id
     WHERE m.user_id = _user_id
       AND m.status = 'active'
       AND (m.effective_to IS NULL OR m.effective_to > now())
       AND t.status = 'active'
       AND (_regulator_id IS NULL OR t.regulator_id = _regulator_id)
       AND (_regulatory_function_id IS NULL
            OR t.regulatory_function_id IS NULL
            OR t.regulatory_function_id = _regulatory_function_id
            OR EXISTS (SELECT 1 FROM public.regulatory_team_mandates tm
                        JOIN public.regulator_mandates rm ON rm.id = tm.regulator_mandate_id
                       WHERE tm.team_id = t.id
                         AND (tm.effective_to IS NULL OR tm.effective_to > now())
                         AND rm.regulatory_function_id = _regulatory_function_id
                         AND rm.status = 'active'))
  ) INTO v_team;

  -- Portfolio coverage: sector / sub-sector / named entity scope.
  SELECT EXISTS (
    SELECT 1
      FROM public.staff_portfolios sp
      LEFT JOIN public.staff_portfolio_scopes ss ON ss.portfolio_id = sp.id
     WHERE sp.user_id = _user_id
       AND sp.status = 'active'
       AND (sp.effective_to IS NULL OR sp.effective_to > now())
       AND (_regulator_id IS NULL OR sp.regulator_id = _regulator_id)
       AND (_regulatory_function_id IS NULL OR sp.regulatory_function_id IS NULL
            OR sp.regulatory_function_id = _regulatory_function_id)
       AND (
         ss.id IS NULL
         OR (ss.entity_id IS NOT NULL AND ss.entity_id = _entity_id)
         OR (ss.sub_sector_id IS NOT NULL AND ss.sub_sector_id = _sub_sector_id)
         OR (ss.sector_id IS NOT NULL AND ss.sector_id = _sector_id)
       )
  ) INTO v_portfolio;

  -- Named entity supervision ownership (canonical register, unchanged).
  IF _entity_id IS NOT NULL THEN
    SELECT EXISTS (
      SELECT 1 FROM public.entity_supervision_assignments a
       WHERE a.entity_id = _entity_id
         AND a.status = 'active'
         AND (a.effective_to IS NULL OR a.effective_to > now())
         AND (a.lead_supervisor_user_id = _user_id
              OR a.alternate_supervisor_user_id = _user_id)
    ) INTO v_named_owner;
  END IF;

  v_allowed := CASE v_mode
    WHEN 'TEAM_POOL'   THEN v_team
    WHEN 'PORTFOLIO'   THEN v_portfolio
    WHEN 'NAMED_ENTITY' THEN v_named_owner
    WHEN 'CASE_ONLY'   THEN true          -- case assignment alone governs; module RPC decides
    ELSE (v_team OR v_portfolio OR v_named_owner)   -- HYBRID
  END;

  IF v_named = 'REQUIRED' AND _entity_id IS NOT NULL AND NOT v_named_owner THEN
    v_allowed := false;
    v_reasons := v_reasons || jsonb_build_array('named_relationship_required');
  END IF;

  IF NOT v_allowed AND v_reasons = '[]'::jsonb THEN
    v_reasons := v_reasons || jsonb_build_array('no_coverage_for_allocation_mode:' || v_mode);
  END IF;

  RETURN jsonb_build_object(
    'can_take', v_allowed,
    'allocation_mode', v_mode,
    'named_relationship_policy', v_named,
    'routing_mode', v_policy->>'routing_mode',
    'team_coverage', v_team,
    'portfolio_coverage', v_portfolio,
    'named_owner', v_named_owner,
    'policy_source', v_policy->>'source',
    'reasons', v_reasons,
    'note', 'coverage only — not a permission or decision authority');
END;
$function$
;
CREATE OR REPLACE FUNCTION public.supervisory_work_item_assign(_work_key text, _assigned_to uuid DEFAULT NULL::uuid, _assigned_team uuid DEFAULT NULL::uuid, _note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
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
END $function$
;
CREATE OR REPLACE FUNCTION public.user_can_access_document_object(_object_name text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  rec record;
BEGIN
  IF uid IS NULL THEN
    RETURN false;
  END IF;

  IF public.is_internal_staff(uid) THEN
    RETURN true;
  END IF;

  SELECT uploaded_by, entity_type, entity_id::text AS entity_id
    INTO rec
    FROM public.documents
   WHERE file_path = _object_name
   LIMIT 1;

  IF NOT FOUND THEN
    SELECT uploaded_by, entity_type, entity_id::text AS entity_id
      INTO rec
      FROM public.file_uploads
     WHERE file_path = _object_name
     LIMIT 1;
  END IF;

  IF NOT FOUND THEN
    RETURN false;
  END IF;

  IF rec.uploaded_by = uid THEN
    RETURN true;
  END IF;

  IF rec.entity_type = 'application' AND rec.entity_id IS NOT NULL THEN
    RETURN EXISTS (
      SELECT 1 FROM public.applications
      WHERE id::text = rec.entity_id AND applicant_id = uid
    );
  END IF;

  RETURN false;
END;
$function$
;
CREATE OR REPLACE FUNCTION public.user_can_upload_document_object(_object_name text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  parts text[];
  top text;
  is_internal boolean;
  is_super boolean;
  v_entity_id uuid;
  v_entity_type text;
BEGIN
  IF uid IS NULL OR _object_name IS NULL OR length(_object_name) = 0 THEN
    RETURN false;
  END IF;

  parts := storage.foldername(_object_name);
  IF parts IS NULL OR array_length(parts, 1) IS NULL OR array_length(parts, 1) < 1 THEN
    -- Files at the bucket root are never allowed.
    RETURN false;
  END IF;

  top := parts[1];

  is_super := public.has_role(uid, 'super_admin'::app_role);
  is_internal := is_super
              OR public.has_role(uid, 'admin'::app_role)
              OR public.has_role(uid, 'supervisor'::app_role)
              OR public.has_role(uid, 'licensing_officer'::app_role)
              OR public.has_role(uid, 'analyst'::app_role);

  -- 1) Self folder: any authenticated user may upload under their own UID.
  --    Applicants are restricted to this branch only.
  IF top = uid::text THEN
    RETURN true;
  END IF;

  -- Beyond this point, only internal users can proceed.
  IF NOT is_internal THEN
    RETURN false;
  END IF;

  -- 2) applications/<application_id>/... — application must exist.
  IF top = 'applications' AND array_length(parts, 1) >= 2 THEN
    BEGIN
      v_entity_id := parts[2]::uuid;
    EXCEPTION WHEN OTHERS THEN
      RETURN false;
    END;
    RETURN EXISTS (SELECT 1 FROM public.applications WHERE id = v_entity_id);
  END IF;

  -- 3) entities/<entity_type>/<entity_id>/... — known entity type + valid uuid.
  IF top = 'entities' AND array_length(parts, 1) >= 3 THEN
    v_entity_type := parts[2];
    BEGIN
      v_entity_id := parts[3]::uuid;
    EXCEPTION WHEN OTHERS THEN
      RETURN false;
    END;
    IF v_entity_type NOT IN ('application','license','licensee','complaint','return','inspection','enforcement') THEN
      RETURN false;
    END IF;
    RETURN true;
  END IF;

  -- 4) reviewers/<reviewer_uid>/... — only own folder, super-admin exempt.
  IF top = 'reviewers' AND array_length(parts, 1) >= 2 THEN
    BEGIN
      v_entity_id := parts[2]::uuid;
    EXCEPTION WHEN OTHERS THEN
      RETURN false;
    END;
    RETURN v_entity_id = uid OR is_super;
  END IF;

  -- Anything else is rejected.
  RETURN false;
END;
$function$
;
CREATE OR REPLACE FUNCTION public.user_meets_assignment_eligibility(_user_id uuid, _function_id uuid, _role_type text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE fn record; req record;
BEGIN
  IF _user_id IS NULL OR _function_id IS NULL THEN RETURN false; END IF;
  SELECT * INTO fn FROM public.regulatory_functions
   WHERE id = _function_id AND status = 'active';
  IF fn IS NULL THEN RETURN false; END IF;

  SELECT * INTO req FROM public.regulatory_function_assignment_requirements r
   WHERE r.regulatory_function_id = _function_id
     AND r.assignment_role_type = _role_type
     AND r.status = 'active'
     AND r.effective_from <= now()
     AND (r.effective_to IS NULL OR r.effective_to > now())
   ORDER BY r.effective_from DESC LIMIT 1;

  IF req IS NULL THEN
    -- no activated requirement: preserve certified behaviour
    RETURN fn.module_key IS NULL
        OR public.has_permission(_user_id, fn.module_key, 'view');
  END IF;

  RETURN public.has_permission(_user_id,
           COALESCE(req.required_module_key, fn.module_key),
           COALESCE(req.required_permission_key, 'view'));
END;
$function$
;
CREATE OR REPLACE FUNCTION public.workflow_diagnostic_for_application(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_app record;
  v_inst record;
  v_steps jsonb;
  v_can jsonb;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('error','UNAUTHORIZED');
  END IF;

  SELECT id, application_number, status, workflow_id, current_step_id, license_type, regulator_id
    INTO v_app FROM public.applications WHERE id = _application_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','NOT_FOUND');
  END IF;

  SELECT id, workflow_id, current_step_id, status
    INTO v_inst FROM public.workflow_instances
   WHERE entity_id = _application_id AND entity_type='application'
   ORDER BY created_at DESC LIMIT 1;

  SELECT jsonb_agg(jsonb_build_object(
    'step_id', s.id, 'step_order', s.step_order, 'name', s.name,
    'approver_role_id', s.approver_role_id, 'role_name', r.name,
    'role_system_role', r.system_role,
    'legacy_approver_role', s.approver_role,
    'allowed_actions', s.allowed_actions,
    'is_current', (s.id = v_inst.current_step_id)
  ) ORDER BY s.step_order) INTO v_steps
  FROM public.approval_steps s
  LEFT JOIN public.roles r ON r.id = s.approver_role_id
  WHERE s.workflow_id = COALESCE(v_inst.workflow_id, v_app.workflow_id);

  IF v_inst.current_step_id IS NOT NULL THEN
    v_can := public.user_can_act_on_workflow_step(v_uid, v_inst.current_step_id);
  END IF;

  RETURN jsonb_build_object(
    'application', to_jsonb(v_app),
    'instance', to_jsonb(v_inst),
    'steps', COALESCE(v_steps, '[]'::jsonb),
    'can_act', v_can
  );
END;
$function$
;
