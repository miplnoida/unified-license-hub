-- Rollback of the staff-sector draft (0331-0395) to the app at 0330. Generated from the live definitions, 24 Dec 2026.
-- Added routines, one table and five fields stay in place, unused: nothing recorded is lost.
SET LOCAL check_function_bodies = off;
CREATE OR REPLACE FUNCTION public.application_workflow_view(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app record;
  v_global boolean;
  v_kind text;
  v_is_post boolean;
  v_reg uuid;
  v_wf uuid;
  v_first uuid;
  v_active boolean;
  v_name text;
  v_steps int := 0;
  v_reason text;
BEGIN
  SELECT id, license_type, regulator_id, data, request_kind, workflow_id, current_step_id
    INTO v_app
    FROM public.applications
   WHERE id = _application_id;
  IF v_app.id IS NULL THEN
    RETURN jsonb_build_object('found', false, 'enabled', false, 'reason','application_not_found');
  END IF;

  SELECT COALESCE((s.value->>'application_review_enabled')::boolean, true) INTO v_global
    FROM public.site_settings s WHERE s.key = 'review_settings';
  v_global := COALESCE(v_global, true);

  v_kind := v_app.request_kind;
  v_is_post := v_kind = 'POST_LICENSE';

  v_reg := public._resolve_effective_regulator(
    v_app.regulator_id,
    NULLIF(btrim(COALESCE(v_app.data->>'sector_id','')),'')::uuid,
    NULLIF(btrim(COALESCE(v_app.data->>'category_id','')),'')::uuid);

  SELECT r.workflow_id, r.first_step_id INTO v_wf, v_first
    FROM public._resolve_application_workflow(
           v_app.license_type, v_reg,
           NULLIF(btrim(COALESCE(v_app.data->>'sector_id','')),'')::uuid,
           NULLIF(btrim(COALESCE(v_app.data->>'category_id','')),'')::uuid,
           v_is_post,
           NULLIF(btrim(COALESCE(v_app.data->>'service_id','')),'')::uuid,
           NULLIF(btrim(COALESCE(v_app.data->>'sub_sector_id','')),'')::uuid) r;

  IF v_wf IS NOT NULL THEN
    SELECT w.is_active, w.name INTO v_active, v_name
      FROM public.approval_workflows w WHERE w.id = v_wf;
    SELECT count(*) INTO v_steps FROM public.approval_steps st WHERE st.workflow_id = v_wf;
  END IF;

  v_reason := CASE
    WHEN NOT v_global THEN 'global_disabled'
    WHEN v_wf IS NULL THEN 'no_matched_workflow'
    WHEN NOT COALESCE(v_active,false) THEN 'workflow_inactive'
    WHEN v_steps = 0 THEN 'no_steps'
    ELSE 'enabled' END;

  RETURN jsonb_build_object(
    'found', true,
    'application_id', _application_id,
    'request_kind', v_kind,
    'is_post_license', v_is_post,
    'global_review_enabled', v_global,
    'workflow_id', v_wf,
    'workflow_name', v_name,
    'workflow_is_active', COALESCE(v_active,false),
    'step_count', v_steps,
    'first_step_id', v_first,
    'attached_workflow_id', v_app.workflow_id,
    'entity_type', CASE WHEN v_is_post THEN 'post_application' ELSE 'pre_application' END,
    'enabled', v_reason = 'enabled',
    'reason', v_reason,
    'open_statuses', to_jsonb(public.post_license_open_statuses()));
END $function$;
CREATE OR REPLACE FUNCTION public.application_work_queue(_stages text[] DEFAULT NULL::text[], _statuses text[] DEFAULT NULL::text[], _sla_states text[] DEFAULT NULL::text[], _waiting_on text DEFAULT NULL::text, _categories text[] DEFAULT NULL::text[], _license_type text DEFAULT NULL::text, _entity_id uuid DEFAULT NULL::uuid, _regulator_id uuid DEFAULT NULL::uuid, _sector_id uuid DEFAULT NULL::uuid, _assigned_to uuid DEFAULT NULL::uuid, _unassigned boolean DEFAULT false, _priorities text[] DEFAULT NULL::text[], _submitted_from timestamp with time zone DEFAULT NULL::timestamp with time zone, _submitted_to timestamp with time zone DEFAULT NULL::timestamp with time zone, _search text DEFAULT NULL::text, _include_closed boolean DEFAULT false, _include_drafts boolean DEFAULT false, _sort text DEFAULT 'priority'::text, _limit integer DEFAULT 25, _offset integer DEFAULT 0)
 RETURNS TABLE(application_id uuid, application_number text, applicant_id uuid, applicant_name text, entity_id uuid, entity_name text, application_category text, license_type text, stage text, stage_label text, status text, status_label text, owner_user_id uuid, owner_name text, team text, priority text, priority_reason text, priority_source text, sla_due_at timestamp with time zone, sla_state text, waiting_on text, blocker_count integer, blockers jsonb, next_action_code text, next_action_label text, next_action_permission text, next_action_href text, submitted_at timestamp with time zone, last_activity_at timestamp with time zone, current_workflow_step text, canonical_href text, total_count bigint)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  WITH scoped AS (
    SELECT v.* FROM public.v_application_case_state v
     WHERE (_include_closed OR NOT v.is_terminal)
       AND (_include_drafts OR v.status <> 'draft')
       AND (_stages IS NULL OR v.stage = ANY(_stages))
       AND (_statuses IS NULL OR v.status = ANY(_statuses))
       AND (_sla_states IS NULL OR v.sla_state = ANY(_sla_states))
       AND (_waiting_on IS NULL OR v.waiting_on = _waiting_on)
       AND (_categories IS NULL OR v.application_category = ANY(_categories))
       AND (_license_type IS NULL OR v.license_type ILIKE '%' || _license_type || '%')
       AND (_entity_id IS NULL OR v.entity_id = _entity_id)
       AND (_regulator_id IS NULL OR v.regulator_id = _regulator_id)
       AND (_sector_id IS NULL OR EXISTS (
             SELECT 1 FROM public.applications a WHERE a.id = v.id
              AND (a.data->>'sector_id' = _sector_id::text
                OR a.data->>'resolved_sector_id' = _sector_id::text)))
       AND (_assigned_to IS NULL OR v.owner_user_id = _assigned_to)
       AND (NOT _unassigned OR v.owner_user_id IS NULL)
       AND (_priorities IS NULL OR v.priority = ANY(_priorities))
       AND (_submitted_from IS NULL OR v.submitted_at >= _submitted_from)
       AND (_submitted_to IS NULL OR v.submitted_at <= _submitted_to)
       AND (_search IS NULL OR btrim(_search) = '' OR
            v.application_number ILIKE '%' || btrim(_search) || '%' OR
            coalesce(v.applicant_name, '') ILIKE '%' || btrim(_search) || '%' OR
            coalesce(v.entity_name, '') ILIKE '%' || btrim(_search) || '%' OR
            coalesce(v.license_type, '') ILIKE '%' || btrim(_search) || '%')
  ), counted AS (SELECT count(*) AS n FROM scoped)
  SELECT s.id, s.application_number, s.applicant_id,
         CASE WHEN s.applicant_org IS NOT NULL AND s.applicant_org <> s.applicant_name
              THEN s.applicant_name || ' (' || s.applicant_org || ')' ELSE s.applicant_name END,
         s.entity_id, s.entity_name, s.application_category, s.license_type,
         s.stage, s.stage_label, s.status, s.status_label,
         s.owner_user_id, s.owner_name, s.team,
         s.priority, s.priority_reason, s.priority_source,
         s.sla_due_at, s.sla_state, s.waiting_on,
         jsonb_array_length(b.blockers)::int, b.blockers,
         na->>'code', na->>'label', na->>'permission', s.canonical_href,
         s.submitted_at, s.last_activity_at, s.current_step_name, s.canonical_href, counted.n
    FROM scoped s
    CROSS JOIN counted
    CROSS JOIN LATERAL (SELECT public.application_blockers(s.id) AS blockers) b
    CROSS JOIN LATERAL (SELECT public.application_next_action(s.stage, 'internal') AS na) n(na)
   ORDER BY
     CASE WHEN _sort = 'priority' THEN
       CASE s.priority WHEN 'critical' THEN 0 WHEN 'high' THEN 1 WHEN 'medium' THEN 2 WHEN 'low' THEN 3 ELSE 4 END
       ELSE NULL END NULLS LAST,
     CASE WHEN _sort = 'sla' THEN
       CASE s.sla_state WHEN 'breached' THEN 0 WHEN 'due_soon' THEN 1 WHEN 'on_track' THEN 2 ELSE 3 END
       ELSE NULL END NULLS LAST,
     CASE WHEN _sort = 'submitted_asc' THEN coalesce(s.submitted_at, s.created_at) ELSE NULL END ASC NULLS LAST,
     CASE WHEN _sort = 'submitted_desc' THEN coalesce(s.submitted_at, s.created_at) ELSE NULL END DESC NULLS LAST,
     CASE WHEN _sort = 'applicant' THEN s.applicant_name ELSE NULL END ASC NULLS LAST,
     CASE WHEN _sort = 'app_number' THEN s.application_number ELSE NULL END ASC NULLS LAST,
     s.sla_due_at NULLS LAST, coalesce(s.submitted_at, s.created_at) DESC
   LIMIT greatest(1, least(coalesce(_limit, 25), 200)) OFFSET greatest(0, coalesce(_offset, 0));
$function$;
CREATE OR REPLACE FUNCTION public.application_workflow_resolve(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app record;
  v_phase text;
  v_types text[];
  v_match record;
BEGIN
  SELECT a.id, a.license_type, a.regulator_id, a.data,
         NULLIF(a.data->>'sector_id','')::uuid AS sector_id,
         NULLIF(a.data->>'sub_sector_id','')::uuid AS sub_sector_id,
         NULLIF(a.data->>'category_id','')::uuid AS category_id,
         NULLIF(a.data->>'service_id','') AS service_id
    INTO v_app FROM public.applications a WHERE a.id = _application_id;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('state','NOT_FOUND','workflow_id',NULL);
  END IF;

  v_phase := CASE WHEN public.application_is_initial_licence(_application_id)
                  THEN 'initial_licensing' ELSE 'post_licensing' END;

  SELECT array_agg(entity_type) INTO v_types
    FROM public.application_workflow_vocabulary WHERE phase = v_phase;

  SELECT w.id, w.name, w.entity_type,
         (CASE WHEN w.service_id IS NOT NULL THEN 16 ELSE 0 END
          + CASE WHEN w.category_id IS NOT NULL THEN 8 ELSE 0 END
          + CASE WHEN w.sub_sector_id IS NOT NULL THEN 4 ELSE 0 END
          + CASE WHEN w.sector_id IS NOT NULL THEN 2 ELSE 0 END
          + CASE WHEN w.license_type IS NOT NULL THEN 1 ELSE 0 END) AS specificity
    INTO v_match
    FROM public.approval_workflows w
   WHERE w.is_active = true
     AND w.retired_at IS NULL
     AND w.entity_type = ANY (v_types)
     AND (w.regulator_id IS NULL OR v_app.regulator_id IS NULL OR w.regulator_id = v_app.regulator_id)
     AND (w.service_id IS NULL OR w.service_id::text = v_app.service_id)
     AND (w.category_id IS NULL OR w.category_id = v_app.category_id)
     AND (w.sub_sector_id IS NULL OR w.sub_sector_id = v_app.sub_sector_id)
     AND (w.sector_id IS NULL OR w.sector_id = v_app.sector_id)
     AND (w.license_type IS NULL OR lower(w.license_type) = lower(COALESCE(v_app.license_type,'')))
     AND EXISTS (SELECT 1 FROM public.approval_steps s WHERE s.workflow_id = w.id)
   ORDER BY specificity DESC, w.updated_at DESC NULLS LAST
   LIMIT 1;

  IF v_match.id IS NULL THEN
    RETURN jsonb_build_object(
      'state','BUSINESS_CONFIGURATION_REQUIRED',
      'phase', v_phase,
      'workflow_id', NULL,
      'reason','No active approval workflow with steps matches this application');
  END IF;

  RETURN jsonb_build_object(
    'state','RESOLVED',
    'phase', v_phase,
    'workflow_id', v_match.id,
    'workflow_name', v_match.name,
    'configured_entity_type', v_match.entity_type,
    'instance_entity_type', 'application',
    'specificity', v_match.specificity);
END $function$;
CREATE OR REPLACE FUNCTION public.application_read_all(_user uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF _user IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;
  IF public.has_permission(_user, 'application_management', 'view_all_entities') THEN RETURN true; END IF;
  RETURN public.has_permission(_user, 'application_management', 'view') AND NOT public.has_external_role(_user);
END;
$function$;
CREATE OR REPLACE FUNCTION public.can_mutate_return_filed(_user_id uuid, _return_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE r public.returns_filed%ROWTYPE; editable_statuses text[] := ARRAY['TEMP','WIP','TBR'];
BEGIN
  IF _user_id IS NULL OR _return_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user_id) THEN RETURN true; END IF;
  IF public.has_permission(_user_id, 'returns_management', 'edit') THEN RETURN true; END IF;
  SELECT * INTO r FROM public.returns_filed WHERE id = _return_id;
  IF NOT FOUND THEN RETURN false; END IF;
  IF (r.workflow_status::text = ANY (editable_statuses)) THEN
    IF r.created_by = _user_id THEN RETURN true; END IF;
    IF EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _user_id AND p.licensee_id IS NOT NULL
               AND (p.licensee_id = r.entity_id OR p.licensee_id = r.on_behalf_of_licensee_id))
      THEN RETURN true; END IF;
    IF EXISTS (SELECT 1 FROM public.ppoc_mapped_licensee_ids(_user_id) AS m(licensee_id)
               WHERE m.licensee_id = r.entity_id OR m.licensee_id = r.on_behalf_of_licensee_id)
      THEN RETURN true; END IF;
    IF public.external_can_access_return_filed(_user_id, r.id, 'can_submit_returns')
      THEN RETURN true; END IF;
  END IF;
  RETURN false;
END $function$;
CREATE OR REPLACE FUNCTION public.can_mutate_application(_user uuid, _application_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT CASE
    WHEN _user IS NULL OR _application_id IS NULL THEN false
    WHEN public.is_super_admin(_user) THEN true
    WHEN public.has_permission(_user, 'application_management','edit') THEN true
    WHEN public.has_permission(_user, 'application_management','workflow_action') THEN true
    ELSE EXISTS (
      SELECT 1 FROM public.applications a
       WHERE a.id = _application_id
         -- Applicant side: only while unsubmitted or a correction is outstanding.
         AND public.application_applicant_can_edit(a.id)
         AND (
           a.applicant_id = _user
           OR public.external_can_access_application(_user, a.id, 'can_submit'::text)
           OR public.external_can_access_application(_user, a.id, 'can_respond_rfi'::text)
         )
    )
  END
$function$;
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
$function$;
CREATE OR REPLACE FUNCTION public.can_mutate_licensee(_user uuid, _licensee_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE s_id uuid;
BEGIN
  IF _user IS NULL OR _licensee_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;
  SELECT sector_id INTO s_id FROM public.licensees WHERE id = _licensee_id;
  RETURN public.has_scoped_permission(_user, 'licensee_management', 'edit', _licensee_id, s_id, NULL);
END;
$function$;
CREATE OR REPLACE FUNCTION public.can_mutate_compliance_return(_user uuid, _return_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT CASE
    WHEN _user IS NULL OR _return_id IS NULL THEN false
    WHEN public.is_super_admin(_user) THEN true
    WHEN public.has_permission(_user, 'compliance_management', 'edit') THEN true
    WHEN public.has_permission(_user, 'compliance_management', 'workflow_action') THEN true
    WHEN EXISTS (
      SELECT 1 FROM public.compliance_returns r
      WHERE r.id = _return_id
        AND r.submitter_id = _user
        AND r.status = ANY (ARRAY['draft','pending','resubmission_requested','rejected'])
    ) THEN true
    WHEN public.has_external_role(_user)
         AND public.external_can_access_compliance_return(_user, _return_id, 'can_submit_returns')
      THEN true
    ELSE false
  END;
$function$;
CREATE OR REPLACE FUNCTION public.application_triage_update(_application_ids uuid[], _priority integer DEFAULT NULL::integer, _priority_reason text DEFAULT NULL::text, _assigned_to uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_now timestamptz := now();
  v_id uuid;
  v_count integer := 0;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Not authenticated' USING ERRCODE = '42501';
  END IF;
  IF NOT public.has_permission(v_uid, 'application_management', 'edit') THEN
    RAISE EXCEPTION 'Application management authority required' USING ERRCODE = '42501';
  END IF;
  IF _application_ids IS NULL OR array_length(_application_ids, 1) IS NULL THEN
    RAISE EXCEPTION 'At least one application is required' USING ERRCODE = '22023';
  END IF;
  IF _priority IS NULL AND _assigned_to IS NULL THEN
    RAISE EXCEPTION 'Provide a priority or an assignee' USING ERRCODE = '22023';
  END IF;
  IF _priority IS NOT NULL AND (_priority < 1 OR _priority > 5) THEN
    RAISE EXCEPTION 'Priority must be between 1 and 5' USING ERRCODE = '22023';
  END IF;

  PERFORM set_config('app.workflow_mutation_context', 'trusted', true);

  FOREACH v_id IN ARRAY _application_ids LOOP
    UPDATE public.applications
       SET priority        = COALESCE(_priority, priority),
           priority_reason = CASE WHEN _priority IS NOT NULL
                                  THEN NULLIF(trim(_priority_reason), '') ELSE priority_reason END,
           priority_set_by = CASE WHEN _priority IS NOT NULL THEN v_uid ELSE priority_set_by END,
           priority_set_at = CASE WHEN _priority IS NOT NULL THEN v_now ELSE priority_set_at END,
           assigned_to     = COALESCE(_assigned_to, assigned_to),
           assigned_by     = CASE WHEN _assigned_to IS NOT NULL THEN v_uid ELSE assigned_by END,
           assigned_at     = CASE WHEN _assigned_to IS NOT NULL THEN v_now ELSE assigned_at END,
           updated_at      = v_now
     WHERE id = v_id;
    IF FOUND THEN
      v_count := v_count + 1;
      PERFORM public.create_audit_log(
        v_uid, 'application_triage_updated', 'application', v_id::text, NULL,
        jsonb_build_object('priority', _priority, 'assigned_to', _assigned_to,
                           'priority_reason', _priority_reason), NULL);
    END IF;
  END LOOP;

  RETURN jsonb_build_object('success', true, 'updated', v_count);
END; $function$;
CREATE OR REPLACE FUNCTION public.can_mutate_license(_user uuid, _license_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE h_id uuid; s_id uuid;
BEGIN
  IF _user IS NULL OR _license_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;
  SELECT holder_id, sector_id INTO h_id, s_id FROM public.licenses WHERE id = _license_id;
  RETURN public.has_scoped_permission(_user, 'license_management', 'edit', h_id, s_id, NULL)
      OR public.has_scoped_permission(_user, 'license_management', 'workflow_action', h_id, s_id, NULL);
END;
$function$;
CREATE OR REPLACE FUNCTION public.can_read_application(_user uuid, _application_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT CASE
    WHEN _user IS NULL OR _application_id IS NULL THEN false
    WHEN public.is_super_admin(_user) THEN true
    WHEN public.has_permission(_user, 'application_management','view_all_entities') THEN true
    ELSE EXISTS (
      SELECT 1 FROM public.applications a
       WHERE a.id = _application_id
         AND (
           a.applicant_id = _user
           OR (public.has_permission(_user, 'application_management','view')
               AND NOT public.has_external_role(_user))
           OR (public.user_licensee_id(_user) IS NOT NULL
               AND a.id IN (SELECT public.application_ids_for_licensee(public.user_licensee_id(_user))))
           OR a.applicant_id IN (
             SELECT p.id FROM public.profiles p
              WHERE p.licensee_id IN (SELECT public.ppoc_mapped_licensee_ids(_user))
           )
           OR public.external_can_access_application(_user, a.id, 'can_view'::text)
         )
    )
  END
$function$;
CREATE OR REPLACE FUNCTION public.can_read_entity_returns(_user_id uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _user_id IS NOT NULL AND (
    public.is_super_admin(_user_id)
    OR (
      public.sec_is_internal_user(_user_id)
      AND (
        public.has_permission(_user_id, 'returns_management', 'view')
        OR public.user_has_entity_assignment(_user_id, _entity_id)
      )
    )
    OR (
      NOT public.sec_is_internal_user(_user_id)
      AND public.entity_external_read_access(_user_id, _entity_id)
    )
  );
$function$;
CREATE OR REPLACE FUNCTION public.can_read_examination_in_domain(_user_id uuid, _entity_id uuid, _domain_code text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.can_read_examination(_user_id, _entity_id)
     AND (
       public.is_super_admin(_user_id)
       OR CASE upper(coalesce(_domain_code, 'PRUDENTIAL'))
            WHEN 'AML_CFT' THEN public.has_permission(_user_id, 'aml_supervision', 'view')
            WHEN 'CONDUCT' THEN public.has_permission(_user_id, 'market_conduct', 'view')
            ELSE public.has_permission(_user_id, 'prudential_supervision', 'view')
              OR public.has_permission(_user_id, 'inspection_management', 'view')
          END
     );
$function$;
CREATE OR REPLACE FUNCTION public.can_read_examination_linked_action(_user uuid, _source_type text, _source_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _source_type = 'examination_finding'
     AND EXISTS (
       SELECT 1
       FROM public.examination_findings f
       JOIN public.examinations e ON e.id = f.examination_id
       WHERE f.id = _source_id
         AND public.can_read_examination(_user, e.entity_id)
     );
$function$;
CREATE OR REPLACE FUNCTION public.can_read_financial_group(_user uuid, _group_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(_user)
      OR public.has_permission(_user, 'prudential_supervision', 'view_all_entities')
      OR EXISTS (
           SELECT 1 FROM public.financial_group_members m
           WHERE m.group_id = _group_id
             AND public.can_read_prudential_entity(_user, m.licensee_id)
         )
      OR EXISTS (
           SELECT 1 FROM public.financial_groups g
           WHERE g.id = _group_id AND g.holding_entity_id IS NOT NULL
             AND public.can_read_prudential_entity(_user, g.holding_entity_id)
         );
$function$;
CREATE OR REPLACE FUNCTION public.can_read_prudential_entity(_user uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(_user)
      OR public.has_permission(_user,'prudential_supervision','view_all_entities')
      OR (
        public.has_permission(_user,'prudential_supervision','view')
        AND (
          _entity_id IS NULL
          OR public.user_has_entity_assignment(_user, _entity_id,
               public.regulatory_function_for_module('prudential_supervision'))
          OR EXISTS (SELECT 1 FROM public.entity_user_access eua
                      WHERE (eua.entity_id=_entity_id AND eua.user_id=_user) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date))
        )
      );
$function$;
CREATE OR REPLACE FUNCTION public.can_read_license_appeal(_user_id uuid, _appeal_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM public.license_appeals la
    JOIN public.applications a ON a.id = la.application_id
    WHERE la.id = _appeal_id
      AND (
        la.filed_by = _user_id
        OR a.applicant_id = _user_id
        OR public.has_permission(_user_id, 'license_appeals', 'view')
        OR public.is_appeal_panel_member(_user_id, la.id)
      )
  );
$function$;
CREATE OR REPLACE FUNCTION public.can_read_licensee(_user uuid, _licensee_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  s_id uuid;
BEGIN
  IF _user IS NULL OR _licensee_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;

  SELECT sector_id INTO s_id FROM public.licensees WHERE id = _licensee_id;

  IF public.has_permission(_user, 'licensee_management', 'view_all_entities')
     OR public.has_permission(_user, 'license_management', 'view_all_entities')
  THEN
    RETURN true;
  END IF;

  IF NOT public.has_external_role(_user)
     AND (
       public.has_scoped_permission(_user, 'licensee_management', 'view', _licensee_id, s_id, NULL)
       OR public.has_scoped_permission(_user, 'license_management', 'view', _licensee_id, s_id, NULL)
     )
  THEN
    RETURN true;
  END IF;

  IF EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _user AND p.licensee_id = _licensee_id) THEN RETURN true; END IF;
  IF EXISTS (SELECT 1 FROM public.ppoc_entity_mappings m
             WHERE m.ppoc_user_id = _user AND m.licensee_id = _licensee_id AND m.is_active = true) THEN RETURN true; END IF;
  IF EXISTS (SELECT 1 FROM public.licensees lc WHERE lc.id = _licensee_id
             AND (lc.lead_regulator_id = _user OR lc.regulator_officer_id = _user
                  OR lc.alternate_regulator_id = _user OR lc.assigned_supervisor_id = _user)) THEN RETURN true; END IF;
  -- Canonical supervision assignment register: an internal officer formally
  -- assigned to this entity can read it (scoped to that entity only).
  IF NOT public.has_external_role(_user)
     AND EXISTS (SELECT 1 FROM public.entity_supervision_assignments a
                  WHERE a.entity_id = _licensee_id
                    AND COALESCE(a.status,'active') = 'active'
                    AND (a.effective_to IS NULL OR a.effective_to > now())
                    AND _user IN (a.lead_supervisor_user_id, a.alternate_supervisor_user_id, a.supervisor_id))
  THEN
    RETURN true;
  END IF;
  RETURN false;
END;
$function$;
CREATE OR REPLACE FUNCTION public.can_read_license(_user uuid, _license_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  h_id uuid;
  s_id uuid;
  app_id uuid;
  lic_entity uuid;
BEGIN
  IF _user IS NULL OR _license_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;

  SELECT holder_id, sector_id, application_id
    INTO h_id, s_id, app_id
  FROM public.licenses WHERE id = _license_id;

  -- Supervisory / internal scoped access (unchanged)
  IF public.has_scoped_permission(_user, 'license_management', 'view', h_id, s_id, NULL) THEN RETURN true; END IF;

  -- Holder side: the licence holder account itself
  IF h_id IS NOT NULL AND h_id = _user THEN RETURN true; END IF;

  -- Holder side: applicant on the originating application
  IF app_id IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.applications a
    WHERE a.id = app_id AND a.applicant_id = _user
  ) THEN RETURN true; END IF;

  -- Entity linked to this licence
  SELECT id INTO lic_entity FROM public.licensees WHERE id = public.entity_for_license(_license_id) LIMIT 1;

  IF lic_entity IS NOT NULL THEN
    IF public.can_read_licensee(_user, lic_entity) THEN RETURN true; END IF;
    IF EXISTS (
      SELECT 1 FROM public.entity_user_access ea
      WHERE (ea.user_id = _user
        AND ea.entity_id = lic_entity
        AND ea.is_active = true
        AND (ea.end_date IS NULL OR ea.end_date >= CURRENT_DATE)) AND public.entity_link_current(ea.is_active, ea.start_date, ea.end_date)
    ) THEN RETURN true; END IF;
  END IF;

  -- Legacy path: holder_id treated as a licensee id (older data)
  IF h_id IS NOT NULL AND public.can_read_licensee(_user, h_id) THEN RETURN true; END IF;

  RETURN false;
END;
$function$;
CREATE OR REPLACE FUNCTION public.can_read_compliance_return(_user uuid, _return_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT CASE
    WHEN _user IS NULL OR _return_id IS NULL THEN false
    WHEN public.is_super_admin(_user) THEN true
    WHEN public.has_permission(_user, 'compliance_management', 'view_all_entities') THEN true
    WHEN public.has_permission(_user, 'compliance_management', 'view')
         AND NOT public.has_external_role(_user) THEN true
    WHEN EXISTS (
      SELECT 1 FROM public.compliance_returns r
      WHERE r.id = _return_id
        AND (
          r.submitter_id = _user
          OR r.on_behalf_of_licensee_id IN (SELECT public.ppoc_mapped_licensee_ids(_user))
          OR r.license_id IN (SELECT public.ppoc_accessible_license_ids(_user))
        )
    ) THEN true
    WHEN public.has_external_role(_user)
         AND (public.external_can_access_compliance_return(_user, _return_id, 'can_view_status')
              OR public.external_can_access_compliance_return(_user, _return_id, 'can_submit_returns'))
      THEN true
    ELSE false
  END;
$function$;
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
$function$;
CREATE OR REPLACE FUNCTION public.can_read_enforcement(_user_id uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT
    public.is_super_admin(_user_id)
    OR public.has_permission(_user_id, 'enforcement_management', 'view_all_entities')
    OR (
      public.has_permission(_user_id, 'enforcement_management', 'view')
      AND (
        _entity_id IS NULL
        OR public.user_has_entity_assignment(_user_id, _entity_id,
             public.regulatory_function_for_module('enforcement_management'))
        OR EXISTS (
          SELECT 1 FROM public.enforcement_actions ea
          WHERE ea.entity_id = _entity_id
            AND _user_id IN (ea.referred_by, ea.opened_by, ea.assigned_to)
        )
      )
    );
$function$;
CREATE OR REPLACE FUNCTION public.can_read_inspection(_user_id uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT
    public.is_super_admin(_user_id)
    OR public.has_permission(_user_id, 'inspection_management', 'view_all_entities')
    OR (
      public.has_permission(_user_id, 'inspection_management', 'view')
      AND (_entity_id IS NULL
           OR public.user_has_entity_assignment(_user_id, _entity_id,
                public.regulatory_function_for_module('inspection_management')))
    );
$function$;
CREATE OR REPLACE FUNCTION public.can_read_return_filed_row(_user_id uuid, _entity_id uuid, _on_behalf_of_licensee_id uuid, _created_by uuid, _return_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE s_id uuid; lic uuid := COALESCE(_entity_id, _on_behalf_of_licensee_id);
BEGIN
  IF _user_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user_id) THEN RETURN true; END IF;
  IF public.has_permission(_user_id, 'returns_management', 'view_all_entities') THEN RETURN true; END IF;
  IF _created_by = _user_id THEN RETURN true; END IF;
  IF lic IS NOT NULL THEN
    SELECT sector_id INTO s_id FROM public.licensees WHERE id = lic;
    IF public.has_scoped_permission(_user_id, 'returns_management', 'view', lic, s_id, _created_by) THEN RETURN true; END IF;
  END IF;
  IF public.user_has_entity_assignment(_user_id, _entity_id)
     OR public.user_has_entity_assignment(_user_id, _on_behalf_of_licensee_id) THEN RETURN true; END IF;
  IF EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _user_id AND p.licensee_id IS NOT NULL
             AND (p.licensee_id = _entity_id OR p.licensee_id = _on_behalf_of_licensee_id)) THEN RETURN true; END IF;
  IF EXISTS (SELECT 1 FROM public.entity_user_access eua
             WHERE (eua.user_id = _user_id AND eua.is_active = true
               AND (eua.end_date IS NULL OR eua.end_date > now())
               AND eua.entity_id = ANY (ARRAY[_entity_id, _on_behalf_of_licensee_id])) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)) THEN RETURN true; END IF;
  IF EXISTS (SELECT 1 FROM public.ppoc_mapped_licensee_ids(_user_id) AS m(licensee_id)
             WHERE m.licensee_id = _entity_id OR m.licensee_id = _on_behalf_of_licensee_id) THEN RETURN true; END IF;
  IF _return_id IS NOT NULL AND (
       public.external_can_access_return_filed(_user_id, _return_id, 'can_view_status')
    OR public.external_can_access_return_filed(_user_id, _return_id, 'can_submit_returns')
  ) THEN RETURN true; END IF;
  RETURN false;
END;
$function$;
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
$function$;
CREATE OR REPLACE FUNCTION public.complaint_scope_require(_complaint_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF _complaint_id IS NULL OR auth.uid() IS NULL THEN RETURN; END IF;
  IF NOT public.is_internal_staff(auth.uid()) THEN RETURN; END IF;
  IF NOT public.complaint_caller_can_read(_complaint_id) THEN
    RAISE EXCEPTION 'not_authorized: outside regulatory scope for this complaint' USING ERRCODE = '42501';
  END IF;
END;
$function$;
CREATE OR REPLACE FUNCTION public.can_view_conduct_investigation(_investigation_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.conduct_investigations ci
    WHERE ci.id = _investigation_id
      AND (
        public.is_super_admin(auth.uid())
        OR public.has_scoped_permission(auth.uid(),'conduct_investigations','view', ci.id, ci.licensee_id,
             (SELECT l.sector_id FROM public.licensees l WHERE l.id = ci.licensee_id), NULL::uuid)
        OR public.has_scoped_permission(auth.uid(),'market_conduct_investigation','view', ci.id, ci.licensee_id,
             (SELECT l.sector_id FROM public.licensees l WHERE l.id = ci.licensee_id), NULL::uuid)
        OR public.has_scoped_permission(auth.uid(),'market_conduct_investigation','access_investigation_workspace', ci.id, ci.licensee_id,
             (SELECT l.sector_id FROM public.licensees l WHERE l.id = ci.licensee_id), NULL::uuid)
      )
  )
$function$;
CREATE OR REPLACE FUNCTION public.can_view_entity_returns(_user_id uuid, _licensee_id uuid, _workflow_status text, _status text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT CASE
    WHEN _user_id IS NULL OR _licensee_id IS NULL THEN false
    WHEN public.is_super_admin(_user_id) THEN true
    WHEN public.has_permission(_user_id, 'returns_management', 'view_all_entities') THEN true
    WHEN public.has_permission(_user_id, 'returns_management', 'view')
      AND public.user_has_entity_assignment(_user_id, _licensee_id,
            public.regulatory_function_for_module('returns_management')) THEN true
    WHEN public.user_has_entity_assignment(_user_id, _licensee_id,
            public.regulatory_function_for_module('returns_management'))
      AND public.is_assignment_only_regulator(_user_id)
      AND public.return_status_is_submitted_lifecycle(
        COALESCE(NULLIF(_workflow_status, ''), _status)
      ) THEN true
    ELSE false
  END;
$function$;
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
$function$;
CREATE OR REPLACE FUNCTION public.can_view_return_filed(_user_id uuid, _return_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM public.returns_filed r
    LEFT JOIN public.profiles p ON p.id = _user_id
    WHERE r.id = _return_id
      AND (
        r.created_by = _user_id
        OR public.can_view_entity_returns(_user_id, r.entity_id, r.workflow_status::text, r.status)
        OR public.can_view_entity_returns(_user_id, r.on_behalf_of_licensee_id, r.workflow_status::text, r.status)
        OR (
          p.licensee_id IS NOT NULL
          AND (p.licensee_id = r.entity_id OR p.licensee_id = r.on_behalf_of_licensee_id)
        )
        OR r.entity_id IN (SELECT public.ppoc_mapped_licensee_ids(_user_id))
        OR r.on_behalf_of_licensee_id IN (SELECT public.ppoc_mapped_licensee_ids(_user_id))
        OR public.external_can_access_return_filed(_user_id, r.id, 'can_submit_returns'::text)
        OR public.external_can_access_return_filed(_user_id, r.id, 'can_view_status'::text)
        OR EXISTS (
          SELECT 1
          FROM public.workflow_instances wi
          JOIN public.approval_steps s ON s.id = wi.current_step_id
          WHERE wi.entity_type IN ('return', 'returns_filed', 'return_filed')
            AND wi.entity_id = r.id
            AND wi.status = 'active'
            AND (
              (
                s.approver_type = 'specific_users'
                AND EXISTS (
                  SELECT 1
                  FROM jsonb_array_elements_text(COALESCE(s.approver_config->'user_ids', '[]'::jsonb)) AS assigned(user_id)
                  WHERE assigned.user_id = _user_id::text
                )
              )
              OR (
                s.approver_type = 'role_based_user'
                AND s.approver_role_id IN (
                  SELECT udr.role_id
                  FROM public.user_dynamic_roles udr
                  WHERE udr.user_id = _user_id
                )
              )
              OR (
                s.approver_role IS NOT NULL
                AND p.role::text = s.approver_role::text
              )
            )
        )
      )
  );
$function$;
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
END $function$;
CREATE OR REPLACE FUNCTION public.can_read_return_filed(_user_id uuid, _return_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE r public.returns_filed%ROWTYPE;
BEGIN
  IF _user_id IS NULL OR _return_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user_id) THEN RETURN true; END IF;
  IF public.has_permission(_user_id, 'returns_management', 'view_all_entities') THEN RETURN true; END IF;
  SELECT * INTO r FROM public.returns_filed WHERE id = _return_id;
  IF NOT FOUND THEN RETURN false; END IF;
  RETURN public.can_read_return_filed_row(_user_id, r.entity_id, r.on_behalf_of_licensee_id, r.created_by, r.id);
END $function$;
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
$function$;
CREATE OR REPLACE FUNCTION public.can_view_entity_returns(_user_id uuid, _licensee_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT
    public.is_super_admin(_user_id)
    OR public.has_permission(_user_id, 'returns_management', 'view_all_entities')
    OR public.user_has_entity_assignment(_user_id, _licensee_id,
         public.regulatory_function_for_module('returns_management'));
$function$;
CREATE OR REPLACE FUNCTION public.conduct_360_snapshot(_entity_id uuid, _window_start date DEFAULT NULL::date, _window_end date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid;
  _ws timestamptz;
  _we timestamptz;
  _pws timestamptz;
  _pwe timestamptz;
  _days integer;
  _lic record;
  _out jsonb;
BEGIN
  _uid := public.conduct_pattern_require(ARRAY['view','run_conduct_analytics','manage_complaints']);

  _we := COALESCE(_window_end, current_date)::timestamptz + interval '1 day' - interval '1 microsecond';
  _ws := COALESCE(_window_start, (COALESCE(_window_end, current_date) - interval '12 months')::date)::timestamptz;
  IF _ws >= _we THEN
    RAISE EXCEPTION 'invalid_window: start must precede end' USING ERRCODE = '22023';
  END IF;
  _days := GREATEST(1, (EXTRACT(EPOCH FROM (_we - _ws)) / 86400)::integer);
  _pwe := _ws - interval '1 microsecond';
  _pws := _ws - (_days || ' days')::interval;

  SELECT l.id, l.name, l.status, l.sector_id, l.sub_sector_id, l.lead_regulator_id,
         l.systemic_importance, l.assigned_supervisor_id, l.regulator_officer_id,
         s.name AS sector_name, ss.name AS sub_sector_name, r.name AS regulator_name
    INTO _lic
    FROM public.licensees l
    LEFT JOIN public.sectors s ON s.id = l.sector_id
    LEFT JOIN public.sub_sectors ss ON ss.id = l.sub_sector_id
    LEFT JOIN public.regulators r ON r.id = l.lead_regulator_id
   WHERE l.id = _entity_id;

  IF _lic.id IS NULL THEN
    RAISE EXCEPTION 'not_found: entity' USING ERRCODE = 'P0002';
  END IF;

  IF NOT (public.is_super_admin(_uid)
          OR public.regulatory_scope_allows(_uid, 'market_conduct', 'view',
               _lic.lead_regulator_id, _lic.sector_id, NULL, _lic.id, _uid)) THEN
    RAISE EXCEPTION 'not_authorized: entity out of regulatory scope' USING ERRCODE = '42501';
  END IF;

  WITH cw AS (
    SELECT c.*, ct.name AS type_name, co.overall_outcome, co.harm_level,
           p.name AS product_name, ch.name AS channel_name, rc.name AS risk_category_name
      FROM public.complaints c
      LEFT JOIN public.complaint_types ct ON ct.id = c.complaint_type_id
      LEFT JOIN public.conduct_products p ON p.id = c.product_id
      LEFT JOIN public.conduct_channels ch ON ch.id = c.channel_id
      LEFT JOIN public.conduct_risk_categories rc ON rc.id = c.conduct_risk_category_id
      LEFT JOIN public.complaint_outcomes co
             ON co.complaint_id = c.id AND co.is_current IS TRUE
     WHERE c.licensee_id = _entity_id
       AND c.created_at >= _ws AND c.created_at <= _we
  ),
  call_ AS (
    SELECT c.* FROM public.complaints c WHERE c.licensee_id = _entity_id
  ),
  cprev AS (
    SELECT c.* FROM public.complaints c
     WHERE c.licensee_id = _entity_id AND c.created_at >= _pws AND c.created_at <= _pwe
  ),
  red AS (
    SELECT r.*, rt.label AS redress_type_name, c.complaint_number
      FROM public.complaint_redress r
      JOIN public.complaints c ON c.id = r.complaint_id
      LEFT JOIN public.complaint_redress_types rt ON rt.id = r.redress_type_id
     WHERE c.licensee_id = _entity_id AND r.created_at >= _ws AND r.created_at <= _we
  ),
  sig AS (
    SELECT s.*, rc.name AS risk_category_name
      FROM public.conduct_signals s
      LEFT JOIN public.conduct_risk_categories rc ON rc.id = s.conduct_risk_category_id
     WHERE s.licensee_id = _entity_id AND s.created_at >= _ws AND s.created_at <= _we
  ),
  pat AS (
    SELECT k.* FROM public.conduct_clusters k
     WHERE k.licensee_id = _entity_id
       AND k.first_detected_at >= _ws AND k.first_detected_at <= _we
  ),
  alr AS (
    SELECT a.*, c.complaint_number, k.reference AS pattern_reference
      FROM public.conduct_alerts a
      LEFT JOIN public.complaints c ON c.id = a.complaint_id
      LEFT JOIN public.conduct_clusters k ON k.raised_alert_id = a.id
     WHERE a.licensee_id = _entity_id AND a.created_at >= _ws AND a.created_at <= _we
  )
  SELECT jsonb_build_object(
    'generated_at', now(),
    'window', jsonb_build_object(
      'start', _ws, 'end', _we, 'days', _days,
      'comparison_start', _pws, 'comparison_end', _pwe
    ),
    'entity', jsonb_build_object(
      'name', _lic.name,
      'licence_status', _lic.status,
      'sector', _lic.sector_name,
      'sub_sector', _lic.sub_sector_name,
      'regulator', _lic.regulator_name,
      'systemic_importance', _lic.systemic_importance,
      'supervisor', (SELECT pr.full_name FROM public.profiles pr WHERE pr.id = _lic.assigned_supervisor_id),
      'portfolio_officer', (SELECT pr.full_name FROM public.profiles pr WHERE pr.id = _lic.regulator_officer_id),
      'licences', COALESCE((
        SELECT jsonb_agg(jsonb_build_object(
                 'reference', li.license_number, 'type', li.license_type,
                 'status', li.status, 'valid_from', li.valid_from, 'valid_until', li.valid_until)
                 ORDER BY li.issued_at DESC NULLS LAST)
          FROM public.licenses li WHERE li.holder_id = _entity_id), '[]'::jsonb),
      'source', 'Entity registry'
    ),
    'posture', jsonb_build_object(
      'measures', jsonb_build_object(
        'complaints_received_in_window', (SELECT count(*) FROM cw),
        'complaints_open_now', (SELECT count(*) FROM call_ c WHERE lower(c.status) NOT IN ('closed','withdrawn','rejected','resolved')),
        'complaints_closed_in_window', (SELECT count(*) FROM call_ c WHERE c.closed_at >= _ws AND c.closed_at <= _we),
        'complaints_upheld_in_window', (SELECT count(*) FROM cw WHERE upper(COALESCE(cw.overall_outcome,'')) LIKE '%UPHELD%' AND upper(COALESCE(cw.overall_outcome,'')) NOT LIKE 'NOT_%'),
        'complaints_overdue_now', (SELECT count(*) FROM call_ c WHERE c.sla_due_at IS NOT NULL AND c.sla_due_at < now() AND lower(c.status) NOT IN ('closed','withdrawn','rejected','resolved')),
        'signals_raised_in_window', (SELECT count(*) FROM sig),
        'signals_open_now', (SELECT count(*) FROM public.conduct_signals s WHERE s.licensee_id = _entity_id AND lower(s.status) NOT IN ('closed','dismissed')),
        'patterns_detected_in_window', (SELECT count(*) FROM pat),
        'patterns_confirmed_now', (SELECT count(*) FROM public.conduct_clusters k WHERE k.licensee_id = _entity_id AND lower(k.status) = 'confirmed'),
        'alerts_raised_in_window', (SELECT count(*) FROM alr),
        'alerts_open_now', (SELECT count(*) FROM public.conduct_alerts a WHERE a.licensee_id = _entity_id AND lower(a.status) NOT IN ('closed','dismissed')),
        'redress_ordered_amount', (SELECT COALESCE(sum(r.amount),0) FROM red r WHERE r.is_required IS TRUE),
        'redress_paid_amount', (SELECT COALESCE(sum(r.amount),0) FROM red r WHERE lower(r.status) IN ('completed','verified','paid'))
      ),
      'source', 'Complaints, signals, patterns and alerts registers'
    ),
    'complaints', jsonb_build_object(
      'measures', jsonb_build_object(
        'total', (SELECT count(*) FROM cw),
        'by_status', COALESCE((SELECT jsonb_object_agg(x.status, x.n) FROM (SELECT COALESCE(status,'unspecified') status, count(*) n FROM cw GROUP BY 1) x), '{}'::jsonb),
        'by_severity', COALESCE((SELECT jsonb_object_agg(x.severity, x.n) FROM (SELECT COALESCE(severity,'unspecified') severity, count(*) n FROM cw GROUP BY 1) x), '{}'::jsonb),
        'by_category', COALESCE((SELECT jsonb_object_agg(x.cat, x.n) FROM (SELECT COALESCE(type_name,'Uncategorised') cat, count(*) n FROM cw GROUP BY 1) x), '{}'::jsonb),
        'by_month', COALESCE((SELECT jsonb_agg(jsonb_build_object('month', m, 'count', n) ORDER BY m)
                                FROM (SELECT to_char(date_trunc('month', created_at), 'YYYY-MM') m, count(*) n FROM cw GROUP BY 1) y), '[]'::jsonb),
        'by_outcome', COALESCE((SELECT jsonb_object_agg(x.oc, x.n) FROM (SELECT COALESCE(overall_outcome,'Outcome not recorded') oc, count(*) n FROM cw GROUP BY 1) x), '{}'::jsonb)
      ),
      'items', COALESCE((SELECT jsonb_agg(jsonb_build_object(
                  'reference', cw.complaint_number,
                  'subject', cw.subject,
                  'category', cw.type_name,
                  'severity', cw.severity,
                  'status', cw.status,
                  'conduct_risk_level', cw.conduct_risk_level,
                  'systemic_potential', cw.systemic_potential,
                  'received_at', cw.created_at,
                  'sla_due_at', cw.sla_due_at,
                  'sla_state', CASE WHEN cw.sla_due_at IS NULL THEN 'not_tracked'
                                    WHEN cw.closed_at IS NOT NULL AND cw.closed_at <= cw.sla_due_at THEN 'met'
                                    WHEN cw.closed_at IS NOT NULL THEN 'breached'
                                    WHEN cw.sla_due_at < now() THEN 'overdue' ELSE 'on_track' END,
                  'closed_at', cw.closed_at,
                  'outcome', cw.overall_outcome,
                  'consumer_harm_level', cw.harm_level,
                  'product', cw.product_name,
                  'channel', cw.channel_name,
                  'href', '/complaints/' || cw.id::text)
                  ORDER BY cw.created_at DESC) FROM cw), '[]'::jsonb),
      'source', 'Complaints register and outcome records'
    ),
    'redress', jsonb_build_object(
      'measures', jsonb_build_object(
        'items_required', (SELECT count(*) FROM red WHERE is_required IS TRUE),
        'items_completed', (SELECT count(*) FROM red WHERE lower(status) IN ('completed','verified','paid')),
        'items_outstanding', (SELECT count(*) FROM red WHERE lower(COALESCE(status,'')) NOT IN ('completed','verified','paid','cancelled')),
        'items_overdue', (SELECT count(*) FROM red WHERE due_date IS NOT NULL AND due_date < current_date AND lower(COALESCE(status,'')) NOT IN ('completed','verified','paid','cancelled')),
        'amount_ordered', (SELECT COALESCE(sum(amount),0) FROM red WHERE is_required IS TRUE),
        'amount_paid', (SELECT COALESCE(sum(amount),0) FROM red WHERE lower(status) IN ('completed','verified','paid')),
        'amount_outstanding', (SELECT COALESCE(sum(amount),0) FROM red WHERE lower(COALESCE(status,'')) NOT IN ('completed','verified','paid','cancelled'))
      ),
      'items', COALESCE((SELECT jsonb_agg(jsonb_build_object(
                  'complaint_reference', red.complaint_number,
                  'redress_type', red.redress_type_name,
                  'affected_party', red.affected_party_label,
                  'amount', red.amount,
                  'currency', red.currency,
                  'action_required', red.action_required,
                  'due_date', red.due_date,
                  'status', red.status,
                  'completed_at', red.completed_at,
                  'verified_at', red.verified_at,
                  'href', '/complaints/' || red.complaint_id::text)
                  ORDER BY red.created_at DESC) FROM red), '[]'::jsonb),
      'source', 'Complaint redress records'
    ),
    'signals', jsonb_build_object(
      'measures', jsonb_build_object(
        'total', (SELECT count(*) FROM sig),
        'by_status', COALESCE((SELECT jsonb_object_agg(x.status, x.n) FROM (SELECT COALESCE(status,'unspecified') status, count(*) n FROM sig GROUP BY 1) x), '{}'::jsonb),
        'by_severity', COALESCE((SELECT jsonb_object_agg(x.severity, x.n) FROM (SELECT COALESCE(severity,'unspecified') severity, count(*) n FROM sig GROUP BY 1) x), '{}'::jsonb),
        'systemic_potential_high', (SELECT count(*) FROM sig WHERE lower(COALESCE(systemic_potential,'')) IN ('high','confirmed'))
      ),
      'items', COALESCE((SELECT jsonb_agg(jsonb_build_object(
                  'reference', sig.reference,
                  'title', sig.title,
                  'source', sig.source_type,
                  'category', COALESCE(sig.signal_category, sig.risk_category_name),
                  'severity', sig.severity,
                  'risk_score', sig.risk_score,
                  'systemic_potential', sig.systemic_potential,
                  'status', sig.status,
                  'raised_at', sig.created_at,
                  'href', '/conduct/signals/' || sig.id::text)
                  ORDER BY sig.created_at DESC) FROM sig), '[]'::jsonb),
      'source', 'Conduct signals register'
    ),
    'patterns', jsonb_build_object(
      'measures', jsonb_build_object(
        'total', (SELECT count(*) FROM pat),
        'confirmed', (SELECT count(*) FROM pat WHERE lower(status) = 'confirmed'),
        'under_review', (SELECT count(*) FROM pat WHERE lower(status) = 'open'),
        'dismissed', (SELECT count(*) FROM pat WHERE lower(status) = 'dismissed')
      ),
      'items', COALESCE((SELECT jsonb_agg(jsonb_build_object(
                  'reference', pat.reference,
                  'title', pat.title,
                  'pattern_type', pat.pattern_type,
                  'rule', pat.rule_code,
                  'rule_version', pat.rule_version,
                  'measure', pat.metric,
                  'measured_value', pat.metric_value,
                  'measure_unit', pat.metric_unit,
                  'threshold_value', pat.threshold_value,
                  'comparison', pat.comparison_operator,
                  'window_start', pat.window_start,
                  'window_end', pat.window_end,
                  'window_days', pat.window_days,
                  'contributing_record_count', pat.member_count,
                  'severity', pat.severity,
                  'status', pat.status,
                  'why_it_matched', pat.match_explanation,
                  'first_detected_at', pat.first_detected_at,
                  'last_evaluated_at', pat.last_evaluated_at,
                  'raised_signal', (SELECT s2.reference FROM public.conduct_signals s2 WHERE s2.id = pat.raised_signal_id),
                  'contributing_records', COALESCE((
                     SELECT jsonb_agg(jsonb_build_object(
                              'type', m.member_type, 'reference', m.member_reference,
                              'title', m.member_title, 'severity', m.member_severity,
                              'occurred_at', m.occurred_at) ORDER BY m.occurred_at DESC)
                       FROM public.conduct_cluster_members m WHERE m.cluster_id = pat.id), '[]'::jsonb),
                  'href', '/conduct/patterns/' || pat.id::text)
                  ORDER BY pat.first_detected_at DESC) FROM pat), '[]'::jsonb),
      'source', 'Deterministic pattern detection (rule outcomes)'
    ),
    'alerts', jsonb_build_object(
      'measures', jsonb_build_object(
        'total', (SELECT count(*) FROM alr),
        'open', (SELECT count(*) FROM alr WHERE lower(status) NOT IN ('closed','dismissed')),
        'by_kind', COALESCE((SELECT jsonb_object_agg(x.kind, x.n) FROM (SELECT COALESCE(kind,'unspecified') kind, count(*) n FROM alr GROUP BY 1) x), '{}'::jsonb),
        'by_severity', COALESCE((SELECT jsonb_object_agg(x.severity, x.n) FROM (SELECT COALESCE(severity,'unspecified') severity, count(*) n FROM alr GROUP BY 1) x), '{}'::jsonb)
      ),
      'items', COALESCE((SELECT jsonb_agg(jsonb_build_object(
                  'title', alr.title,
                  'kind', alr.kind,
                  'severity', alr.severity,
                  'status', alr.status,
                  'origin', COALESCE(alr.source, alr.generated_by),
                  'raised_at', alr.created_at,
                  'closed_at', alr.closed_at,
                  'linked_complaint', alr.complaint_number,
                  'linked_pattern', alr.pattern_reference,
                  'explanation', alr.explanation,
                  'href', '/conduct/alerts/' || alr.id::text)
                  ORDER BY alr.created_at DESC) FROM alr), '[]'::jsonb),
      'source', 'Conduct alerts register'
    ),
    'product_channel', jsonb_build_object(
      'measures', jsonb_build_object(
        'complaints_by_product', COALESCE((SELECT jsonb_object_agg(x.k, x.n) FROM (SELECT COALESCE(product_name,'Not recorded') k, count(*) n FROM cw GROUP BY 1) x), '{}'::jsonb),
        'complaints_by_channel', COALESCE((SELECT jsonb_object_agg(x.k, x.n) FROM (SELECT COALESCE(channel_name,'Not recorded') k, count(*) n FROM cw GROUP BY 1) x), '{}'::jsonb),
        'signals_by_product', COALESCE((SELECT jsonb_object_agg(x.k, x.n) FROM (
            SELECT COALESCE(p.name,'Not recorded') k, count(*) n FROM sig
            LEFT JOIN public.conduct_products p ON p.id = sig.product_id GROUP BY 1) x), '{}'::jsonb),
        'sector_comparison', jsonb_build_object(
          'sector', _lic.sector_name,
          'entity_complaints_in_window', (SELECT count(*) FROM cw),
          'sector_entities_with_complaints', (SELECT count(DISTINCT c.licensee_id) FROM public.complaints c
             JOIN public.licensees l2 ON l2.id = c.licensee_id
            WHERE l2.sector_id = _lic.sector_id AND c.created_at >= _ws AND c.created_at <= _we),
          'sector_complaints_in_window', (SELECT count(*) FROM public.complaints c
             JOIN public.licensees l2 ON l2.id = c.licensee_id
            WHERE l2.sector_id = _lic.sector_id AND c.created_at >= _ws AND c.created_at <= _we),
          'sector_average_complaints_per_entity', (SELECT round(
              (count(*)::numeric / GREATEST(1, count(DISTINCT c.licensee_id))), 2) FROM public.complaints c
             JOIN public.licensees l2 ON l2.id = c.licensee_id
            WHERE l2.sector_id = _lic.sector_id AND c.created_at >= _ws AND c.created_at <= _we)
        )
      ),
      'source', 'Product, channel and sector reference data'
    ),
    'risk_indicators', jsonb_build_object(
      'measures', jsonb_build_object(
        'complaints_by_risk_category', COALESCE((SELECT jsonb_object_agg(x.k, x.n) FROM (SELECT COALESCE(risk_category_name,'Not classified') k, count(*) n FROM cw GROUP BY 1) x), '{}'::jsonb),
        'complaints_by_conduct_risk_level', COALESCE((SELECT jsonb_object_agg(x.k, x.n) FROM (SELECT COALESCE(conduct_risk_level,'Not rated') k, count(*) n FROM cw GROUP BY 1) x), '{}'::jsonb),
        'signals_by_risk_category', COALESCE((SELECT jsonb_object_agg(x.k, x.n) FROM (SELECT COALESCE(risk_category_name,'Not classified') k, count(*) n FROM sig GROUP BY 1) x), '{}'::jsonb),
        'findings_recorded', (SELECT count(*) FROM public.conduct_findings f WHERE f.entity_id = _entity_id AND f.created_at >= _ws AND f.created_at <= _we)
      ),
      'items', COALESCE((SELECT jsonb_agg(jsonb_build_object(
                  'reference', f.finding_reference,
                  'title', f.title,
                  'category', f.category,
                  'severity', f.severity,
                  'risk_rating', f.risk_rating,
                  'status', f.status,
                  'opened_at', f.opened_at,
                  'closed_at', f.closed_at,
                  'last_reviewed_by', (SELECT pr.full_name FROM public.profiles pr WHERE pr.id = f.owner_id))
                  ORDER BY f.created_at DESC)
                FROM public.conduct_findings f
               WHERE f.entity_id = _entity_id AND f.created_at >= _ws AND f.created_at <= _we), '[]'::jsonb),
      'source', 'Conduct risk classifications and recorded findings'
    ),
    'trends', jsonb_build_object(
      'measures', jsonb_build_object(
        'complaints_received', jsonb_build_object(
          'current', (SELECT count(*) FROM cw),
          'previous', (SELECT count(*) FROM cprev),
          'change', (SELECT count(*) FROM cw) - (SELECT count(*) FROM cprev)),
        'complaints_closed', jsonb_build_object(
          'current', (SELECT count(*) FROM call_ c WHERE c.closed_at >= _ws AND c.closed_at <= _we),
          'previous', (SELECT count(*) FROM call_ c WHERE c.closed_at >= _pws AND c.closed_at <= _pwe),
          'change', (SELECT count(*) FROM call_ c WHERE c.closed_at >= _ws AND c.closed_at <= _we)
                    - (SELECT count(*) FROM call_ c WHERE c.closed_at >= _pws AND c.closed_at <= _pwe)),
        'signals_raised', jsonb_build_object(
          'current', (SELECT count(*) FROM sig),
          'previous', (SELECT count(*) FROM public.conduct_signals s WHERE s.licensee_id = _entity_id AND s.created_at >= _pws AND s.created_at <= _pwe),
          'change', (SELECT count(*) FROM sig)
                    - (SELECT count(*) FROM public.conduct_signals s WHERE s.licensee_id = _entity_id AND s.created_at >= _pws AND s.created_at <= _pwe)),
        'patterns_detected', jsonb_build_object(
          'current', (SELECT count(*) FROM pat),
          'previous', (SELECT count(*) FROM public.conduct_clusters k WHERE k.licensee_id = _entity_id AND k.first_detected_at >= _pws AND k.first_detected_at <= _pwe),
          'change', (SELECT count(*) FROM pat)
                    - (SELECT count(*) FROM public.conduct_clusters k WHERE k.licensee_id = _entity_id AND k.first_detected_at >= _pws AND k.first_detected_at <= _pwe)),
        'alerts_raised', jsonb_build_object(
          'current', (SELECT count(*) FROM alr),
          'previous', (SELECT count(*) FROM public.conduct_alerts a WHERE a.licensee_id = _entity_id AND a.created_at >= _pws AND a.created_at <= _pwe),
          'change', (SELECT count(*) FROM alr)
                    - (SELECT count(*) FROM public.conduct_alerts a WHERE a.licensee_id = _entity_id AND a.created_at >= _pws AND a.created_at <= _pwe))
      ),
      'source', 'Window versus preceding equal-length window'
    ),
    'open_items', jsonb_build_object(
      'measures', jsonb_build_object(
        'open_complaints', (SELECT count(*) FROM call_ c WHERE lower(c.status) NOT IN ('closed','withdrawn','rejected','resolved')),
        'open_investigations', (SELECT count(*) FROM public.conduct_investigations i WHERE i.licensee_id = _entity_id AND lower(i.status) NOT IN ('closed','discontinued')),
        'open_information_requests', (SELECT count(*) FROM public.complaint_rfis q WHERE q.licensee_id = _entity_id AND lower(q.status) NOT IN ('closed','cancelled','completed')),
        'open_reconsiderations', (SELECT count(*) FROM public.complaint_reconsiderations rr JOIN public.complaints c ON c.id = rr.complaint_id
                                   WHERE c.licensee_id = _entity_id AND lower(rr.status) NOT IN ('decided','closed','withdrawn')),
        'open_supervisory_actions', (SELECT count(*) FROM public.conduct_actions a WHERE a.entity_id = _entity_id AND lower(a.status) NOT IN ('completed','cancelled','closed')),
        'overdue_supervisory_actions', (SELECT count(*) FROM public.conduct_actions a WHERE a.entity_id = _entity_id AND a.due_date < current_date AND lower(a.status) NOT IN ('completed','cancelled','closed'))
      ),
      'items', (
        COALESCE((SELECT jsonb_agg(jsonb_build_object('type','Investigation','reference',i.code,'title',i.allegation,
                    'status',i.status,'severity',i.severity,'due_date',i.due_date,
                    'href','/conduct/investigations/' || i.id::text) ORDER BY i.created_at DESC)
             FROM public.conduct_investigations i
            WHERE i.licensee_id = _entity_id AND lower(i.status) NOT IN ('closed','discontinued')), '[]'::jsonb)
        || COALESCE((SELECT jsonb_agg(jsonb_build_object('type','Information request','reference',c.complaint_number,
                    'title',q.summary,'status',q.status,'due_date',q.due_at,
                    'href','/complaints/' || q.complaint_id::text) ORDER BY q.raised_at DESC)
             FROM public.complaint_rfis q JOIN public.complaints c ON c.id = q.complaint_id
            WHERE q.licensee_id = _entity_id AND lower(q.status) NOT IN ('closed','cancelled','completed')), '[]'::jsonb)
        || COALESCE((SELECT jsonb_agg(jsonb_build_object('type','Reconsideration','reference',rr.reference,
                    'title',rr.grounds,'status',rr.status,'due_date',NULL,
                    'href','/complaints/' || rr.complaint_id::text) ORDER BY rr.created_at DESC)
             FROM public.complaint_reconsiderations rr JOIN public.complaints c ON c.id = rr.complaint_id
            WHERE c.licensee_id = _entity_id AND lower(rr.status) NOT IN ('decided','closed','withdrawn')), '[]'::jsonb)
        || COALESCE((SELECT jsonb_agg(jsonb_build_object('type','Supervisory action','reference',a.action_type,
                    'title',a.title,'status',a.status,'due_date',a.due_date,
                    'href','/conduct/actions/' || a.id::text) ORDER BY a.created_at DESC)
             FROM public.conduct_actions a
            WHERE a.entity_id = _entity_id AND lower(a.status) NOT IN ('completed','cancelled','closed')), '[]'::jsonb)
      ),
      'source', 'Investigations, information requests, reconsiderations and supervisory actions'
    ),
    'recent_activity', jsonb_build_object(
      'items', COALESCE((
        SELECT jsonb_agg(jsonb_build_object('occurred_at', t.occurred_at, 'activity', t.activity,
                 'reference', t.reference, 'detail', t.detail, 'source', t.src, 'href', t.href)
                 ORDER BY t.occurred_at DESC)
          FROM (
            SELECT cw.created_at AS occurred_at, 'Complaint received' AS activity, cw.complaint_number AS reference,
                   cw.subject AS detail, 'Complaints' AS src, '/complaints/' || cw.id::text AS href FROM cw
            UNION ALL
            SELECT cw.closed_at, 'Complaint closed', cw.complaint_number, COALESCE(cw.overall_outcome, cw.closure_reason),
                   'Complaints', '/complaints/' || cw.id::text FROM cw WHERE cw.closed_at IS NOT NULL
            UNION ALL
            SELECT sig.created_at, 'Conduct signal raised', sig.reference, sig.title, 'Signals',
                   '/conduct/signals/' || sig.id::text FROM sig
            UNION ALL
            SELECT pat.first_detected_at, 'Pattern detected', pat.reference, pat.match_explanation, 'Patterns',
                   '/conduct/patterns/' || pat.id::text FROM pat
            UNION ALL
            SELECT alr.created_at, 'Alert raised', COALESCE(alr.pattern_reference, alr.complaint_number), alr.title,
                   'Alerts', '/conduct/alerts/' || alr.id::text FROM alr
            UNION ALL
            SELECT an.created_at, 'Supervisory note recorded', an.label, an.note, 'Supervisory record', NULL
              FROM public.conduct_supervision_annotations an
             WHERE an.licensee_id = _entity_id AND an.created_at >= _ws AND an.created_at <= _we
          ) t
          WHERE t.occurred_at IS NOT NULL
        ), '[]'::jsonb),
      'source', 'Material conduct events recorded in the window'
    ),
    'provenance', jsonb_build_object(
      'read_model', 'conduct_360_snapshot',
      'content_class', 'fact',
      'deterministic', true,
      'ai_content', false,
      'calculated_at', now(),
      'calculated_for', _lic.name,
      'sections', jsonb_build_array('entity','posture','complaints','redress','signals','patterns','alerts',
                                    'product_channel','risk_indicators','trends','open_items','recent_activity')
    )
  ) INTO _out;

  RETURN _out;
END;
$function$;
CREATE OR REPLACE FUNCTION public.conduct_action_available_actions(_action_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _s record; _uid uuid := auth.uid(); _out jsonb := '[]'::jsonb; _reviewer boolean;
BEGIN
  IF _uid IS NULL THEN RETURN _out; END IF;
  SELECT * INTO _s FROM public.v_conduct_action_state WHERE id = _action_id;
  IF _s IS NULL OR _s.is_terminal THEN RETURN _out; END IF;
  IF NOT public.has_permission(_uid, 'market_conduct', 'edit') THEN RETURN _out; END IF;
  _reviewer := public.has_permission(_uid, 'market_conduct', 'approve')
            OR public.has_permission(_uid, 'market_conduct', 'edit');

  IF _s.assigned_to IS NULL THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','ASSIGN','label','Assign owner','variant','default','enabled',true,'blocked_reason',NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','assigned_to','label','Responsible officer','type','user','required',true),
        jsonb_build_object('name','assigned_team','label','Team','type','text','required',false))));
  END IF;

  IF _s.status = 'open' AND _s.assigned_to IS NOT NULL THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','START','label','Start remediation','variant','default','enabled',true,'blocked_reason',NULL,
      'inputs','[]'::jsonb));
  END IF;

  IF _s.status IN ('open','in_progress','returned') THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','SUBMIT_EVIDENCE','label','Submit remediation evidence','variant','default','enabled',true,'blocked_reason',NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','evidence_summary','label','What has been done','type','textarea','required',true,'min_length',20))));
  END IF;

  IF _s.status = 'under_review' AND _reviewer THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','COMPLETE','label','Accept as satisfied / complete','variant','default','enabled',
      (_s.evidence_status <> 'outstanding'),
      'blocked_reason', CASE WHEN _s.evidence_status = 'outstanding' THEN 'Remediation evidence must be submitted first' ELSE NULL END,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','outcome','label','Outcome','type','text','required',true),
        jsonb_build_object('name','completion_notes','label','Review notes','type','textarea','required',true,'min_length',10))));

    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','RETURN','label','Return for more information','variant','outline','enabled',true,'blocked_reason',NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','reason','label','What is still required','type','textarea','required',true,'min_length',10))));

    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','ESCALATE','label','Unsatisfactory — escalate','variant','outline','enabled',true,'blocked_reason',NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','reason','label','Escalation rationale','type','textarea','required',true,'min_length',20))));
  END IF;

  IF _s.status IN ('open','in_progress','returned','escalated') AND _s.is_overdue THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','ESCALATE','label','Escalate overdue remediation','variant','outline','enabled',true,'blocked_reason',NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','reason','label','Escalation rationale','type','textarea','required',true,'min_length',20))));
  END IF;

  IF public.has_permission(_uid, 'market_conduct', 'approve') THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','WAIVE','label','Waive requirement','variant','outline','enabled',true,'blocked_reason',NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','reason','label','Waiver rationale','type','textarea','required',true,'min_length',20))));
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','CANCEL','label','Cancel requirement','variant','outline','enabled',true,'blocked_reason',NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','reason','label','Cancellation rationale','type','textarea','required',true,'min_length',20))));
  END IF;

  RETURN _out;
END; $function$;
CREATE OR REPLACE FUNCTION public.conduct_cluster_detail(_cluster_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _row public.conduct_clusters;
BEGIN
  _uid := public.conduct_pattern_require(ARRAY['view','run_conduct_analytics','manage_complaints']);
  SELECT * INTO _row FROM public.conduct_clusters WHERE id = _cluster_id;
  IF _row.id IS NULL THEN
    RAISE EXCEPTION 'Pattern not found' USING ERRCODE = 'P0002';
  END IF;
  IF NOT public.is_super_admin(_uid) THEN
    IF NOT public.regulatory_scope_allows(_uid, 'market_conduct', 'view',
           _row.regulator_id, _row.sector_id, NULL, _row.licensee_id, _uid) THEN
      RAISE EXCEPTION 'not_authorized: pattern out of regulatory scope' USING ERRCODE = '42501';
    END IF;
  END IF;

  RETURN jsonb_build_object(
    'cluster', to_jsonb(_row) || jsonb_build_object(
      'entity_name', (SELECT l.name FROM public.licensees l WHERE l.id = _row.licensee_id),
      'product_name', (SELECT p.name FROM public.conduct_products p WHERE p.id = _row.product_id),
      'channel_name', (SELECT ch.name FROM public.conduct_channels ch WHERE ch.id = _row.channel_id),
      'reviewer_name', (SELECT pr.full_name FROM public.profiles pr WHERE pr.id = _row.reviewer_id)),
    'rule', (SELECT to_jsonb(r) FROM public.conduct_monitoring_rules r WHERE r.id = _row.rule_id),
    'rule_version_snapshot', _row.rule_snapshot,
    'members', coalesce((SELECT jsonb_agg(to_jsonb(m) ORDER BY m.occurred_at)
                           FROM public.conduct_cluster_members m WHERE m.cluster_id = _cluster_id), '[]'::jsonb),
    'metrics', coalesce((SELECT jsonb_agg(to_jsonb(x) ORDER BY x.evaluated_at DESC)
                           FROM public.conduct_cluster_metrics x WHERE x.cluster_id = _cluster_id), '[]'::jsonb),
    'history', coalesce((SELECT jsonb_agg(to_jsonb(h) ORDER BY h.created_at DESC)
                           FROM public.conduct_cluster_history h WHERE h.cluster_id = _cluster_id), '[]'::jsonb),
    'evidence', coalesce((SELECT jsonb_agg(jsonb_build_object('id', e.id, 'title', e.title,
                                    'evidence_type', e.evidence_type, 'uploaded_at', e.uploaded_at))
                            FROM public.conduct_evidence e WHERE e.cluster_id = _cluster_id), '[]'::jsonb),
    'raised', jsonb_build_object(
      'signal', (SELECT jsonb_build_object('id', s.id, 'reference', s.reference, 'status', s.status)
                   FROM public.conduct_signals s WHERE s.id = _row.raised_signal_id),
      'alert', (SELECT jsonb_build_object('id', a.id, 'title', a.title, 'status', a.status)
                  FROM public.conduct_alerts a WHERE a.id = _row.raised_alert_id)));
END; $function$;
CREATE OR REPLACE FUNCTION public.conduct_finding_available_actions(_finding_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _f record; _uid uuid := auth.uid(); _out jsonb := '[]'::jsonb;
BEGIN
  IF _uid IS NULL THEN RETURN _out; END IF;
  SELECT * INTO _f FROM public.conduct_findings WHERE id = _finding_id;
  IF _f IS NULL THEN RETURN _out; END IF;
  IF NOT public.has_permission(_uid, 'market_conduct', 'edit') THEN RETURN _out; END IF;
  IF _f.status = 'closed' THEN RETURN _out; END IF;

  IF _f.status IN ('draft','under_analysis','response_received') THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','UPDATE_ANALYSIS','label','Update analysis','variant','outline','enabled',true,'blocked_reason',NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','description','label','Finding analysis','type','textarea','required',true,'min_length',20),
        jsonb_build_object('name','legal_basis','label','Legal / regulatory basis','type','textarea','required',false),
        jsonb_build_object('name','severity','label','Severity','type','select','required',false,'options',jsonb_build_array('low','medium','high','critical')))));
  END IF;

  IF _f.status IN ('draft','under_analysis') THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','REQUEST_ENTITY_RESPONSE','label','Request entity response','variant','default','enabled',
      (coalesce(btrim(_f.description),'') <> ''),
      'blocked_reason', CASE WHEN coalesce(btrim(_f.description),'') = '' THEN 'Record the finding analysis first' ELSE NULL END,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','note','label','What the entity must address','type','textarea','required',true,'min_length',10))));
  END IF;

  IF _f.status = 'awaiting_entity_response' THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','RECORD_RESPONSE','label','Record entity response','variant','default','enabled',true,'blocked_reason',NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','entity_response','label','Entity response','type','textarea','required',true,'min_length',10))));
  END IF;

  IF _f.status IN ('under_analysis','response_received','draft') THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','CONFIRM_FINDING','label','Confirm finding','variant','default','enabled',
      (coalesce(btrim(_f.description),'') <> ''),
      'blocked_reason', CASE WHEN coalesce(btrim(_f.description),'') = '' THEN 'Record the finding analysis first' ELSE NULL END,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','note','label','Confirmation rationale','type','textarea','required',true,'min_length',10),
        jsonb_build_object('name','risk_rating','label','Risk rating','type','select','required',false,
          'options', jsonb_build_array('low','moderate','elevated','high','severe')))));

    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','DISMISS_FINDING','label','Dismiss / false positive','variant','outline','enabled',true,'blocked_reason',NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','reason','label','Why this finding is not sustained','type','textarea','required',true,'min_length',10))));
  END IF;

  IF _f.status = 'confirmed' THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','REQUIRE_REMEDIATION','label','Require remediation','variant','default','enabled',true,'blocked_reason',NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','requirement','label','Required remediation','type','textarea','required',true,'min_length',20),
        jsonb_build_object('name','due_date','label','Remediation due date','type','date','required',true))));

    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','REFER_TO_ENFORCEMENT','label','Refer to enforcement','variant','outline','enabled',
      (_f.investigation_id IS NOT NULL OR _f.complaint_id IS NOT NULL),
      'blocked_reason', CASE WHEN _f.investigation_id IS NULL AND _f.complaint_id IS NULL
        THEN 'Enforcement referral requires a canonical complaint or investigation source' ELSE NULL END,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','note','label','Referral rationale','type','textarea','required',true,'min_length',20))));
  END IF;

  IF _f.status IN ('confirmed','remediation_required','dismissed') THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','CLOSE_FINDING','label','Close finding','variant','outline','enabled',
      NOT EXISTS (SELECT 1 FROM public.conduct_actions a
                   WHERE a.finding_id = _f.id AND a.status NOT IN ('completed','waived','cancelled')),
      'blocked_reason', CASE WHEN EXISTS (SELECT 1 FROM public.conduct_actions a
                   WHERE a.finding_id = _f.id AND a.status NOT IN ('completed','waived','cancelled'))
        THEN 'Outstanding remediation must be completed, waived or cancelled first' ELSE NULL END,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','note','label','Closure rationale','type','textarea','required',true,'min_length',10))));
  END IF;

  RETURN _out;
END; $function$;
CREATE OR REPLACE FUNCTION public.conduct_action_register(_statuses text[] DEFAULT NULL::text[], _source_types text[] DEFAULT NULL::text[], _entity_id uuid DEFAULT NULL::uuid, _assigned_to uuid DEFAULT NULL::uuid, _unassigned boolean DEFAULT false, _overdue_only boolean DEFAULT false, _search text DEFAULT NULL::text, _include_closed boolean DEFAULT false, _limit integer DEFAULT 50, _offset integer DEFAULT 0)
 RETURNS TABLE(id uuid, action_reference text, title text, description text, action_type text, source_type text, source_id uuid, source_reference text, source_href text, finding_id uuid, finding_reference text, entity_id uuid, entity_name text, status text, stage_label text, is_terminal boolean, assigned_to uuid, assigned_to_name text, assigned_team text, due_date date, sla_due_at timestamp with time zone, sla_state text, is_overdue boolean, evidence_status text, evidence_count bigint, waiting_on text, next_action_label text, last_activity_at timestamp with time zone, canonical_href text, total_count bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.conduct_require('market_conduct', 'view');
  RETURN QUERY
  WITH scoped AS (
    SELECT s.* FROM public.v_conduct_action_state s
     WHERE (_include_closed OR NOT s.is_terminal)
       AND (_statuses IS NULL OR s.status = ANY(_statuses))
       AND (_source_types IS NULL OR s.source_type = ANY(_source_types))
       AND (_entity_id IS NULL OR s.entity_id = _entity_id)
       AND (_assigned_to IS NULL OR s.assigned_to = _assigned_to)
       AND (NOT coalesce(_unassigned, false) OR s.assigned_to IS NULL)
       AND (NOT coalesce(_overdue_only, false) OR s.is_overdue)
       AND (_search IS NULL OR btrim(_search) = '' OR
            s.action_reference ILIKE '%' || btrim(_search) || '%' OR
            coalesce(s.title, '') ILIKE '%' || btrim(_search) || '%' OR
            coalesce(s.description, '') ILIKE '%' || btrim(_search) || '%' OR
            coalesce(s.entity_name, '') ILIKE '%' || btrim(_search) || '%')
  ), counted AS (SELECT count(*) AS n FROM scoped)
  SELECT s.id, s.action_reference, s.title, s.description, s.action_type,
         s.source_type, s.source_id,
         coalesce(s.finding_reference, s.investigation_code, s.complaint_number, NULL),
         CASE
           WHEN s.source_type = 'complaint' THEN '/complaints/' || s.source_id
           WHEN s.source_type = 'conduct_investigation' THEN '/conduct/investigations/' || s.source_id
           WHEN s.source_type = 'conduct_finding' THEN '/conduct/findings/' || s.source_id
           WHEN s.source_type = 'thematic_review' THEN '/supervision/thematic-reviews/' || s.source_id
           WHEN s.source_type = 'enforcement' THEN '/enforcement/' || s.source_id
           ELSE NULL END,
         s.finding_id, s.finding_reference,
         s.entity_id, s.entity_name, s.status, s.stage_label, s.is_terminal,
         s.assigned_to, s.assigned_to_name, s.assigned_team,
         s.due_date, s.sla_due_at, s.sla_state, s.is_overdue,
         s.evidence_status, s.evidence_count, s.waiting_on, s.next_action_label,
         s.last_activity_at, '/conduct/actions/' || s.id, counted.n
    FROM scoped s CROSS JOIN counted
   ORDER BY CASE s.sla_state WHEN 'breached' THEN 0 WHEN 'due_soon' THEN 1 WHEN 'on_track' THEN 2 ELSE 3 END,
            s.due_date NULLS LAST, s.created_at DESC
   LIMIT greatest(1, least(coalesce(_limit, 50), 200)) OFFSET greatest(0, coalesce(_offset, 0));
END; $function$;
CREATE OR REPLACE FUNCTION public.conduct_closure_readiness(_investigation_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT jsonb_build_object(
    'unfinalised_interviews', (
      SELECT count(*) FROM public.conduct_interviews i
      WHERE i.investigation_id = _investigation_id
        AND coalesce(i.status,'') NOT IN ('recorded','cancelled')),
    'evidence_count', (
      SELECT count(*) FROM public.conduct_evidence e
      WHERE e.investigation_id = _investigation_id),
    'open_actions', (
      SELECT count(*) FROM public.conduct_actions a
      WHERE a.source_module = 'investigation' AND a.source_id = _investigation_id
        AND a.status IN ('open','in_progress')),
    'has_enforcement_link', (
      SELECT EXISTS (SELECT 1 FROM public.conduct_investigation_closures c
                     WHERE c.investigation_id = _investigation_id
                       AND c.status IN ('draft','pending_approval')
                       AND c.enforcement_action_id IS NOT NULL))
  )
$function$;
CREATE OR REPLACE FUNCTION public.conduct_alert_register(_statuses text[] DEFAULT NULL::text[], _severities text[] DEFAULT NULL::text[], _entity_id uuid DEFAULT NULL::uuid, _search text DEFAULT NULL::text, _include_closed boolean DEFAULT false, _limit integer DEFAULT 50, _offset integer DEFAULT 0)
 RETURNS TABLE(id uuid, reference text, kind text, source text, entity_id uuid, entity_name text, product_name text, channel_name text, risk_category_name text, rule_id uuid, rule_version integer, threshold_value numeric, severity text, status text, disposition text, disposition_reason text, explanation text, observation_start timestamp with time zone, observation_end timestamp with time zone, generated_at timestamp with time zone, acknowledged_by uuid, acknowledged_by_name text, acknowledged_at timestamp with time zone, complaint_id uuid, complaint_href text, investigation_id uuid, investigation_href text, title text, last_activity_at timestamp with time zone, canonical_href text, total_count bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.conduct_require('market_conduct', 'view');
  RETURN QUERY
  WITH scoped AS (
    SELECT a.*, l.name AS entity_name, pr.name AS product_name, ch.name AS channel_name,
           rc.name AS risk_category_name, p.full_name AS acknowledged_by_name
      FROM public.conduct_alerts a
      LEFT JOIN public.licensees l ON l.id = a.licensee_id
      LEFT JOIN public.conduct_products pr ON pr.id = a.product_id
      LEFT JOIN public.conduct_channels ch ON ch.id = a.channel_id
      LEFT JOIN public.conduct_risk_categories rc ON rc.id = a.conduct_risk_category_id
      LEFT JOIN public.profiles p ON p.id = a.acknowledged_by
     WHERE (_include_closed OR a.status NOT IN ('closed', 'dismissed'))
       AND (_statuses IS NULL OR a.status = ANY(_statuses))
       AND (_severities IS NULL OR a.severity = ANY(_severities))
       AND (_entity_id IS NULL OR a.licensee_id = _entity_id)
       AND (_search IS NULL OR btrim(_search) = '' OR
            coalesce(a.title, '') ILIKE '%' || btrim(_search) || '%' OR
            coalesce(l.name, '') ILIKE '%' || btrim(_search) || '%')
  ), counted AS (SELECT count(*) AS n FROM scoped)
  SELECT s.id, 'AL-' || upper(left(s.id::text, 8)), s.kind, coalesce(s.source, s.generated_by),
         s.licensee_id, s.entity_name, s.product_name, s.channel_name, s.risk_category_name,
         s.triage_rule_id, s.rule_version, s.threshold_value,
         s.severity, s.status, s.disposition, s.disposition_reason,
         s.explanation,
         coalesce(s.observation_start, s.window_start), coalesce(s.observation_end, s.window_end),
         s.created_at, s.acknowledged_by, s.acknowledged_by_name, s.acknowledged_at,
         s.complaint_id, CASE WHEN s.complaint_id IS NOT NULL THEN '/complaints/' || s.complaint_id ELSE NULL END,
         s.investigation_id, CASE WHEN s.investigation_id IS NOT NULL THEN '/conduct/investigations/' || s.investigation_id ELSE NULL END,
         s.title, greatest(s.updated_at, s.created_at),
         '/conduct/alerts?alert=' || s.id, counted.n
    FROM scoped s CROSS JOIN counted
   ORDER BY CASE s.severity WHEN 'critical' THEN 0 WHEN 'high' THEN 1 WHEN 'medium' THEN 2 ELSE 3 END,
            s.created_at DESC
   LIMIT greatest(1, least(coalesce(_limit, 50), 200)) OFFSET greatest(0, coalesce(_offset, 0));
END; $function$;
CREATE OR REPLACE FUNCTION public.conduct_entity_audit_history(_entity_id uuid)
 RETURNS TABLE(logged_at timestamp with time zone, actor_id uuid, action_type text, object_type text, object_id text, justification text, before_value jsonb, after_value jsonb)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT cal.timestamp AS logged_at, cal.user_id AS actor_id, cal.action_type::text,
         cal.object_type, cal.object_id::text, cal.justification, cal.before_value, cal.after_value
  FROM public.compliance_audit_logs cal
  WHERE cal.object_type IN ('complaint','conduct_alert','conduct_action','conduct_investigation','conduct_evidence','thematic_review','conduct_monitoring_rule','licensee')
    AND (
      cal.object_id = _entity_id::text
      OR cal.object_id IN (SELECT id::text FROM public.complaints WHERE licensee_id = _entity_id)
      OR cal.object_id IN (SELECT id::text FROM public.conduct_alerts WHERE licensee_id = _entity_id)
      OR cal.object_id IN (SELECT id::text FROM public.conduct_actions WHERE entity_id = _entity_id)
      OR cal.object_id IN (SELECT id::text FROM public.conduct_investigations WHERE licensee_id = _entity_id)
    )
  ORDER BY cal.timestamp DESC
  LIMIT 500;
$function$;
CREATE OR REPLACE FUNCTION public.conduct_alert_register_counts(_entity_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _res jsonb;
BEGIN
  PERFORM public.conduct_require('market_conduct', 'view');
  SELECT jsonb_build_object(
    'open', count(*) FILTER (WHERE a.status = 'open'),
    'acknowledged', count(*) FILTER (WHERE a.status = 'acknowledged'),
    'high_severity_open', count(*) FILTER (WHERE a.status NOT IN ('closed','dismissed') AND a.severity IN ('high','critical')),
    'promoted', count(*) FILTER (WHERE a.investigation_id IS NOT NULL),
    'closed', count(*) FILTER (WHERE a.status IN ('closed','dismissed'))) INTO _res
  FROM public.conduct_alerts a
  WHERE (_entity_id IS NULL OR a.licensee_id = _entity_id);
  RETURN coalesce(_res, '{}'::jsonb);
END; $function$;
CREATE OR REPLACE FUNCTION public.conduct_entity_profile_summary(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT jsonb_build_object(
    'complaints_total',   (SELECT count(*) FROM complaints WHERE licensee_id = _entity_id),
    'complaints_open',    (SELECT count(*) FROM complaints WHERE licensee_id = _entity_id AND status NOT IN ('resolved','closed','rejected')),
    'complaints_high',    (SELECT count(*) FROM complaints WHERE licensee_id = _entity_id AND severity IN ('high','critical')),
    'complaints_repeat',  (SELECT count(*) FROM complaints WHERE licensee_id = _entity_id AND coalesce(repeat_complaint_count,0) > 1),
    'alerts_open',        (SELECT count(*) FROM conduct_alerts WHERE licensee_id = _entity_id AND status = 'open'),
    'actions_open',       (SELECT count(*) FROM conduct_actions WHERE entity_id = _entity_id AND status NOT IN ('completed','waived','cancelled')),
    'investigations_open',(SELECT count(*) FROM conduct_investigations WHERE licensee_id = _entity_id AND status <> 'closed'),
    'thematic_reviews',   (SELECT count(*) FROM thematic_review_entities WHERE licensee_id = _entity_id)
  );
$function$;
CREATE OR REPLACE FUNCTION public.conduct_action_case(_action_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _s record;
BEGIN
  PERFORM public.conduct_require('market_conduct', 'view');
  SELECT * INTO _s FROM public.v_conduct_action_state WHERE id = _action_id;
  IF _s IS NULL THEN RAISE EXCEPTION 'Remediation requirement not found' USING ERRCODE = 'P0002'; END IF;
  RETURN to_jsonb(_s) || jsonb_build_object(
    'entity_href', CASE WHEN _s.entity_id IS NOT NULL THEN '/entities/' || _s.entity_id ELSE NULL END,
    'source_href', CASE
      WHEN _s.source_type = 'complaint' THEN '/complaints/' || _s.source_id
      WHEN _s.source_type = 'conduct_investigation' THEN '/conduct/investigations/' || _s.source_id
      WHEN _s.source_type = 'conduct_finding' THEN '/conduct/findings/' || _s.source_id
      WHEN _s.source_type = 'thematic_review' THEN '/supervision/thematic-reviews/' || _s.source_id
      WHEN _s.source_type = 'enforcement' THEN '/enforcement/' || _s.source_id
      ELSE NULL END,
    'available_actions', public.conduct_action_available_actions(_action_id),
    'evidence', (SELECT coalesce(jsonb_agg(jsonb_build_object(
        'id', e.id, 'title', e.title, 'evidence_type', e.evidence_type,
        'restricted', e.restricted, 'uploaded_at', e.uploaded_at) ORDER BY e.uploaded_at DESC), '[]'::jsonb)
      FROM public.conduct_evidence e WHERE e.action_id = _action_id));
END; $function$;
CREATE OR REPLACE FUNCTION public.conduct_cluster_register(_statuses text[] DEFAULT NULL::text[], _pattern_types text[] DEFAULT NULL::text[], _severities text[] DEFAULT NULL::text[], _entity_id uuid DEFAULT NULL::uuid, _rule_id uuid DEFAULT NULL::uuid, _search text DEFAULT NULL::text, _limit integer DEFAULT 50, _offset integer DEFAULT 0)
 RETURNS TABLE(id uuid, reference text, title text, pattern_type text, rule_id uuid, rule_code text, rule_version integer, metric text, metric_value numeric, metric_unit text, threshold_value numeric, comparison_operator text, window_start timestamp with time zone, window_end timestamp with time zone, window_days integer, member_count integer, severity text, systemic_member_count integer, distinct_entity_count integer, entity_id uuid, entity_name text, sector_id uuid, product_name text, channel_name text, status text, reviewer_id uuid, reviewer_name text, reviewed_at timestamp with time zone, raised_signal_id uuid, raised_alert_id uuid, match_explanation text, first_detected_at timestamp with time zone, last_evaluated_at timestamp with time zone, evaluation_count integer, evidence_count bigint, canonical_href text, total_count bigint)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid;
BEGIN
  _uid := public.conduct_pattern_require(ARRAY['view','run_conduct_analytics','manage_complaints']);
  RETURN QUERY
  WITH base AS (
    SELECT c.* FROM public.conduct_clusters c
     WHERE (_statuses IS NULL OR c.status = ANY (_statuses))
       AND (_pattern_types IS NULL OR c.pattern_type = ANY (_pattern_types))
       AND (_severities IS NULL OR c.severity = ANY (_severities))
       AND (_entity_id IS NULL OR c.licensee_id = _entity_id)
       AND (_rule_id IS NULL OR c.rule_id = _rule_id)
       AND (_search IS NULL OR c.reference ILIKE '%' || _search || '%'
            OR c.title ILIKE '%' || _search || '%')
       AND (public.is_super_admin(_uid)
            OR public.regulatory_scope_allows(_uid, 'market_conduct', 'view',
                 c.regulator_id, c.sector_id, NULL, c.licensee_id, _uid))
  ), counted AS (SELECT count(*) AS n FROM base)
  SELECT b.id, b.reference, b.title, b.pattern_type, b.rule_id, b.rule_code, b.rule_version,
         b.metric, b.metric_value, b.metric_unit, b.threshold_value, b.comparison_operator,
         b.window_start, b.window_end, b.window_days, b.member_count, b.severity,
         b.systemic_member_count, b.distinct_entity_count, b.licensee_id, l.name,
         b.sector_id, p.name, ch.name, b.status, b.reviewer_id, pr.full_name, b.reviewed_at,
         b.raised_signal_id, b.raised_alert_id, b.match_explanation,
         b.first_detected_at, b.last_evaluated_at, b.evaluation_count,
         (SELECT count(*) FROM public.conduct_evidence e WHERE e.cluster_id = b.id),
         '/conduct/patterns/' || b.id::text,
         (SELECT n FROM counted)
    FROM base b
    LEFT JOIN public.licensees l ON l.id = b.licensee_id
    LEFT JOIN public.conduct_products p ON p.id = b.product_id
    LEFT JOIN public.conduct_channels ch ON ch.id = b.channel_id
    LEFT JOIN public.profiles pr ON pr.id = b.reviewer_id
   ORDER BY b.last_evaluated_at DESC, b.reference DESC
   LIMIT coalesce(_limit, 50) OFFSET coalesce(_offset, 0);
END; $function$;
CREATE OR REPLACE FUNCTION public.conduct_action_register_counts(_entity_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _res jsonb;
BEGIN
  PERFORM public.conduct_require('market_conduct', 'view');
  SELECT jsonb_build_object(
    'total_open', count(*) FILTER (WHERE NOT s.is_terminal),
    'overdue', count(*) FILTER (WHERE s.is_overdue),
    'under_review', count(*) FILTER (WHERE s.status = 'under_review'),
    'unassigned', count(*) FILTER (WHERE NOT s.is_terminal AND s.assigned_to IS NULL),
    'evidence_outstanding', count(*) FILTER (WHERE NOT s.is_terminal AND s.evidence_status = 'outstanding'),
    'escalated', count(*) FILTER (WHERE s.status = 'escalated'),
    'completed', count(*) FILTER (WHERE s.status = 'completed'),
    'waived', count(*) FILTER (WHERE s.status = 'waived'),
    'cancelled', count(*) FILTER (WHERE s.status = 'cancelled'),
    'by_status', coalesce(jsonb_object_agg(s.status, s.n) FILTER (WHERE false), '{}'::jsonb))
    INTO _res
  FROM (SELECT v.*, 1 AS n FROM public.v_conduct_action_state v
         WHERE (_entity_id IS NULL OR v.entity_id = _entity_id)) s;

  SELECT coalesce(_res, '{}'::jsonb) || jsonb_build_object(
    'by_status', coalesce((SELECT jsonb_object_agg(x.status, x.n) FROM (
      SELECT v.status, count(*) AS n FROM public.v_conduct_action_state v
       WHERE (_entity_id IS NULL OR v.entity_id = _entity_id)
       GROUP BY v.status) x), '{}'::jsonb)) INTO _res;
  RETURN coalesce(_res, '{}'::jsonb);
END; $function$;
CREATE OR REPLACE FUNCTION public.conduct_related_cases(_case_type text, _case_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_entity uuid;
BEGIN
  IF v_user IS NULL OR NOT public.is_internal_staff(v_user) THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;
  IF _case_type NOT IN ('complaint', 'conduct_investigation') THEN
    RAISE EXCEPTION 'unsupported_case_type' USING ERRCODE = '22023';
  END IF;

  IF _case_type = 'complaint' THEN
    SELECT licensee_id INTO v_entity FROM public.complaints WHERE id = _case_id;
  ELSE
    SELECT licensee_id INTO v_entity FROM public.conduct_investigations WHERE id = _case_id;
  END IF;

  RETURN jsonb_build_object(
    'case_type', _case_type,
    'case_id', _case_id,
    'entity', CASE WHEN v_entity IS NOT NULL THEN jsonb_build_object(
        'id', v_entity,
        'name', (SELECT l.name FROM public.licensees l WHERE l.id = v_entity),
        'href', '/entities/' || v_entity) END,
    'enforcement', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', e.id, 'case_number', e.case_number,
               'status', e.status, 'source_kind', COALESCE(e.source_kind, e.source_type),
               'href', '/enforcement/' || e.id) ORDER BY e.created_at DESC), '[]'::jsonb)
        FROM public.enforcement_actions e
       WHERE (_case_type = 'complaint'
              AND ((e.source_type = 'complaint' AND e.source_id = _case_id)
                   OR (e.source_kind = 'COMPLAINT' AND e.source_reference_id = _case_id)
                   OR e.id IN (SELECT c.enforcement_action_id FROM public.complaints c WHERE c.id = _case_id)))
          OR (_case_type = 'conduct_investigation'
              AND ((e.source_type = 'conduct_investigation' AND e.source_id = _case_id)
                   OR (e.source_kind = 'CONDUCT_INVESTIGATION' AND e.source_reference_id = _case_id)
                   OR e.source_investigation_id = _case_id))),
    'investigations', CASE WHEN _case_type = 'complaint' THEN (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', i.id, 'code', i.code, 'status', i.status,
               'href', '/conduct/investigations/' || i.id) ORDER BY i.created_at DESC), '[]'::jsonb)
        FROM public.conduct_investigations i
       WHERE i.source_type = 'complaint' AND i.source_id = _case_id) ELSE '[]'::jsonb END,
    'complaints', CASE WHEN _case_type = 'conduct_investigation' THEN (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', c.id, 'reference', c.complaint_number,
               'status', c.status, 'href', '/complaints/' || c.id) ORDER BY c.created_at DESC), '[]'::jsonb)
        FROM public.complaints c
       WHERE c.id IN (SELECT i.source_id FROM public.conduct_investigations i
                       WHERE i.id = _case_id AND i.source_type = 'complaint')) ELSE '[]'::jsonb END,
    'alerts', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', a.id, 'title', a.title, 'status', a.status,
               'severity', a.severity, 'href', '/conduct/alerts') ORDER BY a.created_at DESC), '[]'::jsonb)
        FROM public.conduct_alerts a
       WHERE (_case_type = 'complaint' AND a.complaint_id = _case_id)
          OR (_case_type = 'conduct_investigation' AND a.investigation_id = _case_id)),
    'findings', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', f.id, 'reference', f.finding_reference,
               'title', f.title, 'status', f.status, 'risk_rating', f.risk_rating,
               'href', '/conduct/findings/' || f.id) ORDER BY f.created_at DESC), '[]'::jsonb)
        FROM public.conduct_findings f
       WHERE (_case_type = 'complaint' AND f.complaint_id = _case_id)
          OR (_case_type = 'conduct_investigation' AND f.investigation_id = _case_id)),
    'remediation_actions', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', ac.id, 'title', ac.title, 'status', ac.status,
               'due_date', ac.due_date, 'href', '/conduct/actions/' || ac.id) ORDER BY ac.created_at DESC), '[]'::jsonb)
        FROM public.conduct_actions ac
       WHERE (ac.source_module = _case_type AND ac.source_id = _case_id)
          OR ac.finding_id IN (
               SELECT f.id FROM public.conduct_findings f
                WHERE (_case_type = 'complaint' AND f.complaint_id = _case_id)
                   OR (_case_type = 'conduct_investigation' AND f.investigation_id = _case_id))),
    'correspondence', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', t.id, 'reference', t.reference,
               'subject', t.subject, 'thread_state', t.thread_state,
               'last_activity_at', COALESCE(t.last_message_at, t.received_at),
               'href', '/correspondence/' || t.id) ORDER BY COALESCE(t.last_message_at, t.received_at) DESC), '[]'::jsonb)
        FROM public.correspondence_threads t
       WHERE t.source_type = _case_type AND t.source_id = _case_id)
  );
END $function$;
CREATE OR REPLACE FUNCTION public.conduct_signal_case(_signal_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _s public.conduct_signals;
BEGIN
  PERFORM public.conduct_signal_require(ARRAY['view']);
  SELECT * INTO _s FROM public.conduct_signals WHERE id = _signal_id;
  IF _s.id IS NULL THEN RAISE EXCEPTION 'signal_not_found' USING ERRCODE = 'P0002'; END IF;

  RETURN jsonb_build_object(
    'signal', to_jsonb(_s)
      || jsonb_build_object(
           'entity_name', (SELECT l.name FROM public.licensees l WHERE l.id = _s.licensee_id),
           'owner_name', (SELECT p.full_name FROM public.profiles p WHERE p.id = _s.owner_id),
           'risk_category_name', (SELECT rc.name FROM public.conduct_risk_categories rc WHERE rc.id = _s.conduct_risk_category_id)),
    'sources', coalesce((SELECT jsonb_agg(to_jsonb(sr) ORDER BY sr.created_at)
                           FROM public.conduct_signal_sources sr WHERE sr.signal_id = _signal_id), '[]'::jsonb),
    'alerts', coalesce((SELECT jsonb_agg(jsonb_build_object(
                            'link_id', al.id, 'link_type', al.link_type, 'rationale', al.rationale,
                            'alert_id', a.id, 'alert_title', a.title, 'alert_status', a.status,
                            'alert_severity', a.severity, 'alert_created_at', a.created_at)
                            ORDER BY al.created_at)
                          FROM public.conduct_signal_alert_links al
                          JOIN public.conduct_alerts a ON a.id = al.alert_id
                         WHERE al.signal_id = _signal_id), '[]'::jsonb),
    'evidence', coalesce((SELECT jsonb_agg(jsonb_build_object(
                            'id', e.id, 'title', e.title, 'evidence_type', e.evidence_type,
                            'restricted', e.restricted, 'uploaded_at', e.uploaded_at)
                            ORDER BY e.uploaded_at)
                          FROM public.conduct_evidence e WHERE e.signal_id = _signal_id), '[]'::jsonb),
    'history', coalesce((SELECT jsonb_agg(to_jsonb(h) ORDER BY h.created_at DESC)
                          FROM public.conduct_signal_history h WHERE h.signal_id = _signal_id), '[]'::jsonb));
END; $function$;
CREATE OR REPLACE FUNCTION public.conduct_intel_aggregate(_period_start date, _period_end date, _regulator_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_from timestamptz := _period_start::timestamptz;
  v_to   timestamptz := (_period_end + 1)::timestamptz;
  v_result jsonb;
BEGIN
  IF NOT public.can_view_conduct_intelligence() THEN
    RAISE EXCEPTION 'Not authorised' USING ERRCODE='42501';
  END IF;

  WITH cmp AS (
    SELECT * FROM public.complaints
    WHERE created_at >= v_from AND created_at < v_to
      AND (_regulator_id IS NULL OR regulator_id = _regulator_id)
  ), alerts AS (
    SELECT * FROM public.conduct_alerts
    WHERE created_at >= v_from AND created_at < v_to
      AND (_regulator_id IS NULL OR regulator_id = _regulator_id)
  ), thm AS (
    SELECT * FROM public.thematic_reviews
    WHERE (closed_at >= v_from AND closed_at < v_to)
      AND (_regulator_id IS NULL OR regulator_id = _regulator_id)
  ), enf AS (
    SELECT * FROM public.enforcement_actions
    WHERE date_opened >= _period_start AND date_opened <= _period_end
  )
  SELECT jsonb_build_object(
    'period', jsonb_build_object('start', _period_start, 'end', _period_end),
    'generated_at', now(),
    'complaint_volume', jsonb_build_object(
      'total', (SELECT count(*) FROM cmp),
      'resolved', (SELECT count(*) FROM cmp WHERE resolved_at IS NOT NULL),
      'open', (SELECT count(*) FROM cmp WHERE resolved_at IS NULL),
      'sla_breached', (SELECT count(*) FROM cmp WHERE sla_due_at IS NOT NULL
                        AND COALESCE(resolved_at, now()) > sla_due_at),
      'vulnerable', (SELECT count(*) FROM cmp WHERE vulnerability_indicator),
      'repeat', (SELECT count(*) FROM cmp WHERE COALESCE(repeat_complaint_count,0) > 0),
      'by_severity', COALESCE((SELECT jsonb_object_agg(k, n) FROM (
          SELECT COALESCE(severity,'unspecified') AS k, count(*) AS n FROM cmp GROUP BY 1) s), '{}'::jsonb),
      'by_month', COALESCE((SELECT jsonb_agg(jsonb_build_object('bucket', b, 'count', n) ORDER BY b) FROM (
          SELECT to_char(date_trunc('month', created_at),'YYYY-MM') AS b, count(*) AS n
          FROM cmp GROUP BY 1) m), '[]'::jsonb)
    ),
    'top_issues', jsonb_build_object(
      'by_category', COALESCE((SELECT jsonb_agg(x ORDER BY (x->>'count')::int DESC) FROM (
          SELECT jsonb_build_object('label', COALESCE(rc.name,'Uncategorised'), 'count', count(*)) AS x
          FROM cmp LEFT JOIN public.conduct_risk_categories rc ON rc.id = cmp.conduct_risk_category_id
          GROUP BY rc.name ORDER BY count(*) DESC LIMIT 10) a), '[]'::jsonb),
      'by_product', COALESCE((SELECT jsonb_agg(x ORDER BY (x->>'count')::int DESC) FROM (
          SELECT jsonb_build_object('label', COALESCE(p.name,'Unspecified'), 'count', count(*)) AS x
          FROM cmp LEFT JOIN public.conduct_products p ON p.id = cmp.product_id
          GROUP BY p.name ORDER BY count(*) DESC LIMIT 10) a), '[]'::jsonb),
      'by_channel', COALESCE((SELECT jsonb_agg(x ORDER BY (x->>'count')::int DESC) FROM (
          SELECT jsonb_build_object('label', COALESCE(ch.name,'Unspecified'), 'count', count(*)) AS x
          FROM cmp LEFT JOIN public.conduct_channels ch ON ch.id = cmp.channel_id
          GROUP BY ch.name ORDER BY count(*) DESC LIMIT 10) a), '[]'::jsonb),
      'by_entity', COALESCE((SELECT jsonb_agg(x ORDER BY (x->>'count')::int DESC) FROM (
          SELECT jsonb_build_object('label', COALESCE(l.name,'Unattributed'), 'count', count(*)) AS x
          FROM cmp LEFT JOIN public.licensees l ON l.id = cmp.licensee_id
          GROUP BY l.name ORDER BY count(*) DESC LIMIT 10) a), '[]'::jsonb)
    ),
    'pattern_alerts', jsonb_build_object(
      'total', (SELECT count(*) FROM alerts),
      'open', (SELECT count(*) FROM alerts WHERE status NOT IN ('closed','dismissed')),
      'closed', (SELECT count(*) FROM alerts WHERE status IN ('closed','dismissed')),
      'by_severity', COALESCE((SELECT jsonb_object_agg(k, n) FROM (
          SELECT COALESCE(severity,'unspecified') AS k, count(*) AS n FROM alerts GROUP BY 1) s), '{}'::jsonb),
      'by_kind', COALESCE((SELECT jsonb_agg(x ORDER BY (x->>'count')::int DESC) FROM (
          SELECT jsonb_build_object('label', COALESCE(kind,'unspecified'), 'count', count(*)) AS x
          FROM alerts GROUP BY kind ORDER BY count(*) DESC LIMIT 10) a), '[]'::jsonb)
    ),
    'thematic_reviews', jsonb_build_object(
      'closed', (SELECT count(*) FROM thm),
      'items', COALESCE((SELECT jsonb_agg(jsonb_build_object(
            'code', t.code, 'title', t.title, 'closed_at', t.closed_at,
            'findings', (SELECT count(*) FROM public.thematic_review_findings f WHERE f.review_id = t.id),
            'summary', left(COALESCE(t.closure_summary,''), 500))
          ORDER BY t.closed_at DESC) FROM thm t), '[]'::jsonb)
    ),
    'enforcement', jsonb_build_object(
      'total', (SELECT count(*) FROM enf),
      'penalty_total', COALESCE((SELECT sum(COALESCE(penalty_amount,0)) FROM enf), 0),
      'by_type', COALESCE((SELECT jsonb_agg(x ORDER BY (x->>'count')::int DESC) FROM (
          SELECT jsonb_build_object('label', COALESCE(enforcement_type,'unspecified'), 'count', count(*)) AS x
          FROM enf GROUP BY enforcement_type ORDER BY count(*) DESC LIMIT 10) a), '[]'::jsonb),
      'by_status', COALESCE((SELECT jsonb_object_agg(k, n) FROM (
          SELECT COALESCE(status,'unspecified') AS k, count(*) AS n FROM enf GROUP BY 1) s), '{}'::jsonb)
    )
  ) INTO v_result;

  RETURN v_result;
END $function$;
CREATE OR REPLACE FUNCTION public.conduct_finding_register(_statuses text[] DEFAULT NULL::text[], _entity_id uuid DEFAULT NULL::uuid, _source_type text DEFAULT NULL::text, _investigation_id uuid DEFAULT NULL::uuid, _complaint_id uuid DEFAULT NULL::uuid, _search text DEFAULT NULL::text, _include_closed boolean DEFAULT false, _limit integer DEFAULT 50, _offset integer DEFAULT 0)
 RETURNS TABLE(id uuid, finding_reference text, title text, source_type text, source_id uuid, source_href text, investigation_id uuid, complaint_id uuid, entity_id uuid, entity_name text, category text, severity text, risk_rating text, status text, owner_id uuid, owner_name text, owner_team text, remediation_required boolean, open_remediation bigint, evidence_count bigint, enforcement_referred_at timestamp with time zone, opened_at timestamp with time zone, closed_at timestamp with time zone, last_activity_at timestamp with time zone, canonical_href text, total_count bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.conduct_require('market_conduct', 'view');
  RETURN QUERY
  WITH scoped AS (
    SELECT f.*, l.name AS entity_name, p.full_name AS owner_name
      FROM public.conduct_findings f
      LEFT JOIN public.licensees l ON l.id = f.entity_id
      LEFT JOIN public.profiles p ON p.id = f.owner_id
     WHERE (_include_closed OR f.status <> 'closed')
       AND (_statuses IS NULL OR f.status = ANY(_statuses))
       AND (_entity_id IS NULL OR f.entity_id = _entity_id)
       AND (_source_type IS NULL OR f.source_type = _source_type)
       AND (_investigation_id IS NULL OR f.investigation_id = _investigation_id)
       AND (_complaint_id IS NULL OR f.complaint_id = _complaint_id)
       AND (_search IS NULL OR btrim(_search) = '' OR
            f.finding_reference ILIKE '%' || btrim(_search) || '%' OR
            f.title ILIKE '%' || btrim(_search) || '%' OR
            coalesce(l.name, '') ILIKE '%' || btrim(_search) || '%')
  ), counted AS (SELECT count(*) AS n FROM scoped)
  SELECT s.id, s.finding_reference, s.title, s.source_type, s.source_id,
         CASE
           WHEN s.source_type = 'conduct_investigation' THEN '/conduct/investigations/' || s.source_id
           WHEN s.source_type = 'complaint' THEN '/complaints/' || s.source_id
           WHEN s.source_type = 'conduct_alert' THEN '/conduct/alerts?alert=' || s.source_id
           ELSE NULL END,
         s.investigation_id, s.complaint_id, s.entity_id, s.entity_name, s.category,
         s.severity, s.risk_rating, s.status, s.owner_id, s.owner_name, s.owner_team,
         s.remediation_required,
         (SELECT count(*) FROM public.conduct_actions a
           WHERE a.finding_id = s.id AND a.status NOT IN ('completed','waived','cancelled')),
         (SELECT count(*) FROM public.conduct_evidence e WHERE e.finding_id = s.id),
         s.enforcement_referred_at, s.opened_at, s.closed_at,
         greatest(s.updated_at, s.created_at),
         '/conduct/findings/' || s.id,
         counted.n
    FROM scoped s CROSS JOIN counted
   ORDER BY CASE s.severity WHEN 'critical' THEN 0 WHEN 'high' THEN 1 WHEN 'medium' THEN 2 ELSE 3 END,
            s.opened_at DESC
   LIMIT greatest(1, least(coalesce(_limit, 50), 200)) OFFSET greatest(0, coalesce(_offset, 0));
END; $function$;
CREATE OR REPLACE FUNCTION public.conduct_supervision_learning(_limit integer DEFAULT 25)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE res jsonb;
BEGIN
  IF NOT public.can_view_conduct_intelligence() THEN
    RAISE EXCEPTION 'Not authorised to view conduct supervision data';
  END IF;

  SELECT COALESCE(jsonb_agg(x ORDER BY occurred_at DESC), '[]'::jsonb) INTO res
  FROM (
    SELECT jsonb_build_object('source','thematic_review','id',t.id,'ref',t.code,'title',t.title,
             'learning', public.jsonb_to_learning_text(t.regulatory_learning),'occurred_at',COALESCE(t.closed_at, t.updated_at),
             'href','/supervision/thematic-reviews/'||t.id) AS x,
           COALESCE(t.closed_at, t.updated_at) AS occurred_at
    FROM public.thematic_reviews t
    WHERE public.jsonb_to_learning_text(t.regulatory_learning) IS NOT NULL

    UNION ALL

    SELECT jsonb_build_object('source','investigation','id',cc.investigation_id,'ref',i.code,
             'title',COALESCE(i.allegation,'Investigation closure'),'learning',cc.regulatory_learning,
             'occurred_at',COALESCE(cc.approved_at, cc.updated_at),
             'href','/conduct/investigations/'||cc.investigation_id) AS x,
           COALESCE(cc.approved_at, cc.updated_at) AS occurred_at
    FROM public.conduct_investigation_closures cc
    JOIN public.conduct_investigations i ON i.id = cc.investigation_id
    WHERE cc.regulatory_learning IS NOT NULL AND length(trim(cc.regulatory_learning)) > 0
      AND cc.status = 'approved'
  ) s
  LIMIT _limit;

  RETURN res;
END;
$function$;
CREATE OR REPLACE FUNCTION public.conduct_signal_register(_statuses text[] DEFAULT NULL::text[], _severities text[] DEFAULT NULL::text[], _source_types text[] DEFAULT NULL::text[], _entity_id uuid DEFAULT NULL::uuid, _owner_id uuid DEFAULT NULL::uuid, _search text DEFAULT NULL::text, _include_disposed boolean DEFAULT false, _limit integer DEFAULT 50, _offset integer DEFAULT 0)
 RETURNS TABLE(id uuid, reference text, title text, summary text, source_type text, signal_category text, severity text, risk_score numeric, systemic_potential text, status text, entity_id uuid, entity_name text, sector_id uuid, product_name text, channel_name text, risk_category_name text, owner_id uuid, owner_name text, rationale text, disposition text, disposition_reason text, created_at timestamp with time zone, validated_at timestamp with time zone, dismissed_at timestamp with time zone, escalated_at timestamp with time zone, escalated_alert_id uuid, alert_links bigint, source_links bigint, evidence_count bigint, last_activity_at timestamp with time zone, canonical_href text, total_count bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.conduct_signal_require(ARRAY['view']);
  RETURN QUERY
  WITH scoped AS (
    SELECT s.*, l.name AS entity_name, pr.name AS product_name, ch.name AS channel_name,
           rc.name AS risk_category_name, p.full_name AS owner_name
      FROM public.conduct_signals s
      LEFT JOIN public.licensees l ON l.id = s.licensee_id
      LEFT JOIN public.conduct_products pr ON pr.id = s.product_id
      LEFT JOIN public.conduct_channels ch ON ch.id = s.channel_id
      LEFT JOIN public.conduct_risk_categories rc ON rc.id = s.conduct_risk_category_id
      LEFT JOIN public.profiles p ON p.id = s.owner_id
     WHERE (_include_disposed OR s.status NOT IN ('dismissed','closed'))
       AND (_statuses IS NULL OR s.status = ANY(_statuses))
       AND (_severities IS NULL OR s.severity = ANY(_severities))
       AND (_source_types IS NULL OR s.source_type = ANY(_source_types))
       AND (_entity_id IS NULL OR s.licensee_id = _entity_id)
       AND (_owner_id IS NULL OR s.owner_id = _owner_id)
       AND (_search IS NULL OR btrim(_search) = '' OR
            s.reference ILIKE '%' || btrim(_search) || '%' OR
            coalesce(s.title,'') ILIKE '%' || btrim(_search) || '%' OR
            coalesce(l.name,'') ILIKE '%' || btrim(_search) || '%')
  ), counted AS (SELECT count(*) AS n FROM scoped)
  SELECT s.id, s.reference, s.title, s.summary, s.source_type, s.signal_category,
         s.severity, s.risk_score, s.systemic_potential, s.status,
         s.licensee_id, s.entity_name, s.sector_id, s.product_name, s.channel_name,
         s.risk_category_name, s.owner_id, s.owner_name, s.rationale,
         s.disposition, s.disposition_reason,
         s.created_at, s.validated_at, s.dismissed_at, s.escalated_at, s.escalated_alert_id,
         (SELECT count(*) FROM public.conduct_signal_alert_links al WHERE al.signal_id = s.id),
         (SELECT count(*) FROM public.conduct_signal_sources sr WHERE sr.signal_id = s.id),
         (SELECT count(*) FROM public.conduct_evidence e WHERE e.signal_id = s.id),
         greatest(s.updated_at, s.created_at),
         '/conduct/signals/' || s.id,
         counted.n
    FROM scoped s, counted
   ORDER BY CASE s.severity WHEN 'critical' THEN 0 WHEN 'high' THEN 1 WHEN 'medium' THEN 2 ELSE 3 END,
            s.created_at DESC
   LIMIT greatest(coalesce(_limit, 50), 1) OFFSET greatest(coalesce(_offset, 0), 0);
END; $function$;
CREATE OR REPLACE FUNCTION public.conduct_supervision_loop_cases(_stage text, _entity_id uuid DEFAULT NULL::uuid, _from date DEFAULT ((CURRENT_DATE - '1 year'::interval))::date, _to date DEFAULT CURRENT_DATE, _sector_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  ents uuid[];
  out_rows jsonb;
BEGIN
  IF NOT public.can_view_conduct_intelligence() THEN
    RAISE EXCEPTION 'Not authorised to view conduct supervision data';
  END IF;

  SELECT COALESCE(array_agg(l.id), ARRAY[]::uuid[]) INTO ents
  FROM public.licensees l
  WHERE (_entity_id IS NULL OR l.id = _entity_id)
    AND (_sector_id IS NULL OR l.sector_id = _sector_id);

  IF _stage IN ('complaints_received','classified','closed') THEN
    SELECT COALESCE(jsonb_agg(x ORDER BY x->>'occurred_at' DESC), '[]'::jsonb) INTO out_rows
    FROM (
      SELECT jsonb_build_object(
        'id', c.id, 'ref', c.complaint_number, 'title', c.subject,
        'status', c.status, 'severity', c.severity,
        'entity', l.name, 'occurred_at', c.created_at, 'kind', 'complaint',
        'href', '/complaints/' || c.id
      ) x
      FROM public.complaints c
      LEFT JOIN public.licensees l ON l.id = c.licensee_id
      WHERE c.licensee_id = ANY(ents)
        AND c.created_at::date BETWEEN _from AND _to
        AND (
          _stage = 'complaints_received'
          OR (_stage = 'classified' AND (c.conduct_risk_category_id IS NOT NULL OR c.complaint_type_id IS NOT NULL))
          OR (_stage = 'closed' AND (c.closed_at IS NOT NULL OR c.resolved_at IS NOT NULL OR c.status IN ('closed','resolved')))
        )
      LIMIT 300
    ) s;
  ELSIF _stage = 'investigated' THEN
    SELECT COALESCE(jsonb_agg(x ORDER BY x->>'occurred_at' DESC), '[]'::jsonb) INTO out_rows
    FROM (
      SELECT jsonb_build_object(
        'id', i.id, 'ref', i.code, 'title', i.allegation,
        'status', i.status, 'severity', i.severity,
        'entity', l.name, 'occurred_at', i.created_at, 'kind', 'investigation',
        'href', '/conduct/investigations/' || i.id
      ) x
      FROM public.conduct_investigations i
      LEFT JOIN public.licensees l ON l.id = i.licensee_id
      WHERE i.licensee_id = ANY(ents) AND i.created_at::date BETWEEN _from AND _to
      LIMIT 300
    ) s;
  ELSIF _stage IN ('enforcement','compliance') THEN
    SELECT COALESCE(jsonb_agg(x ORDER BY x->>'occurred_at' DESC), '[]'::jsonb) INTO out_rows
    FROM (
      SELECT jsonb_build_object(
        'id', e.id, 'ref', e.case_number, 'title', COALESCE(e.enforcement_type, 'Enforcement action'),
        'status', e.status, 'severity', NULL,
        'entity', l.name, 'occurred_at', e.date_opened, 'kind', 'enforcement',
        'href', '/enforcement/' || e.id
      ) x
      FROM public.enforcement_actions e
      LEFT JOIN public.licensees l ON l.id = e.entity_id
      WHERE e.entity_id = ANY(ents) AND e.date_opened::date BETWEEN _from AND _to
        AND (_stage = 'enforcement' OR e.resolution_date IS NOT NULL OR e.closed_at IS NOT NULL
             OR e.status IN ('closed','resolved','complied','completed'))
      LIMIT 300
    ) s;
  ELSIF _stage IN ('monitoring','recurrences') THEN
    SELECT COALESCE(jsonb_agg(x ORDER BY x->>'occurred_at' DESC), '[]'::jsonb) INTO out_rows
    FROM (
      SELECT jsonb_build_object(
        'id', m.id, 'ref', 'MON-' || LEFT(m.id::text, 8), 'title', COALESCE(m.entity_reporting_requirement, 'Post-closure monitoring'),
        'status', m.status, 'severity', NULL,
        'entity', l.name, 'occurred_at', COALESCE(m.start_date::timestamptz, m.created_at), 'kind', 'monitoring',
        'href', '/conduct/investigations/' || m.investigation_id
      ) x
      FROM public.conduct_post_closure_monitoring m
      LEFT JOIN public.licensees l ON l.id = m.licensee_id
      WHERE m.licensee_id = ANY(ents)
        AND (_stage = 'monitoring' OR EXISTS (
          SELECT 1 FROM public.conduct_monitoring_results r
          WHERE r.entity_id = m.licensee_id AND r.matched
            AND r.evaluated_at >= COALESCE(m.start_date, m.created_at::date)
        ))
      LIMIT 300
    ) s;
  ELSE
    out_rows := '[]'::jsonb;
  END IF;

  RETURN out_rows;
END;
$function$;
CREATE OR REPLACE FUNCTION public.conduct_supervision_loop_summary(_entity_id uuid DEFAULT NULL::uuid, _from date DEFAULT ((CURRENT_DATE - '1 year'::interval))::date, _to date DEFAULT CURRENT_DATE, _sector_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v jsonb;
  ents uuid[];
BEGIN
  IF NOT public.can_view_conduct_intelligence() THEN
    RAISE EXCEPTION 'Not authorised to view conduct supervision data';
  END IF;

  SELECT array_agg(l.id) INTO ents
  FROM public.licensees l
  WHERE (_entity_id IS NULL OR l.id = _entity_id)
    AND (_sector_id IS NULL OR l.sector_id = _sector_id);

  ents := COALESCE(ents, ARRAY[]::uuid[]);

  WITH c AS (
    SELECT * FROM public.complaints
    WHERE licensee_id = ANY(ents)
      AND created_at::date BETWEEN _from AND _to
  ), inv AS (
    SELECT * FROM public.conduct_investigations
    WHERE licensee_id = ANY(ents)
      AND created_at::date BETWEEN _from AND _to
  ), enf AS (
    SELECT * FROM public.enforcement_actions
    WHERE entity_id = ANY(ents)
      AND date_opened::date BETWEEN _from AND _to
  ), mon AS (
    SELECT * FROM public.conduct_post_closure_monitoring
    WHERE licensee_id = ANY(ents)
  ), rec AS (
    SELECT DISTINCT m.id
    FROM public.conduct_post_closure_monitoring m
    JOIN public.conduct_monitoring_results r
      ON r.entity_id = m.licensee_id AND r.matched
     AND r.evaluated_at >= COALESCE(m.start_date, m.created_at::date)
    WHERE m.licensee_id = ANY(ents)
  ), t2e AS (
    SELECT e.id,
           (SELECT MIN(x.created_at) FROM public.complaints x
             WHERE x.licensee_id = e.entity_id AND x.created_at <= e.date_opened) AS first_complaint,
           e.date_opened, e.resolution_date, e.closed_at, e.status, e.entity_id
    FROM enf e
  ), prepost AS (
    SELECT e.entity_id, e.date_opened,
      (SELECT COUNT(*) FROM public.complaints x
        WHERE x.licensee_id = e.entity_id
          AND x.created_at >= e.date_opened - INTERVAL '180 days'
          AND x.created_at < e.date_opened) AS pre_ct,
      (SELECT COUNT(*) FROM public.complaints x
        WHERE x.licensee_id = e.entity_id
          AND x.created_at > e.date_opened
          AND x.created_at <= e.date_opened + INTERVAL '180 days') AS post_ct
    FROM enf e
  )
  SELECT jsonb_build_object(
    'entity_count', cardinality(ents),
    'funnel', jsonb_build_object(
      'complaints_received', (SELECT COUNT(*) FROM c),
      'classified', (SELECT COUNT(*) FROM c WHERE conduct_risk_category_id IS NOT NULL OR complaint_type_id IS NOT NULL),
      'investigated', (SELECT COUNT(*) FROM inv),
      'enforcement', (SELECT COUNT(*) FROM enf),
      'compliance', (SELECT COUNT(*) FROM enf WHERE resolution_date IS NOT NULL OR closed_at IS NOT NULL OR status IN ('closed','resolved','complied','completed')),
      'closed', (SELECT COUNT(*) FROM c WHERE closed_at IS NOT NULL OR resolved_at IS NOT NULL OR status IN ('closed','resolved')),
      'monitoring', (SELECT COUNT(*) FROM mon),
      'recurrences', (SELECT COUNT(*) FROM rec)
    ),
    'severity_mix', COALESCE((
      SELECT jsonb_object_agg(COALESCE(severity,'unspecified'), n)
      FROM (SELECT severity, COUNT(*) n FROM c GROUP BY severity) s
    ), '{}'::jsonb),
    'effectiveness', jsonb_build_object(
      'time_to_enforcement_avg_days', (SELECT ROUND(AVG(EXTRACT(EPOCH FROM (date_opened - first_complaint))/86400)::numeric,1) FROM t2e WHERE first_complaint IS NOT NULL),
      'time_to_enforcement_min_days', (SELECT ROUND(MIN(EXTRACT(EPOCH FROM (date_opened - first_complaint))/86400)::numeric,1) FROM t2e WHERE first_complaint IS NOT NULL),
      'time_to_enforcement_max_days', (SELECT ROUND(MAX(EXTRACT(EPOCH FROM (date_opened - first_complaint))/86400)::numeric,1) FROM t2e WHERE first_complaint IS NOT NULL),
      'time_to_compliance_avg_days', (SELECT ROUND(AVG(EXTRACT(EPOCH FROM (COALESCE(resolution_date::timestamptz, closed_at) - date_opened))/86400)::numeric,1) FROM t2e WHERE COALESCE(resolution_date::timestamptz, closed_at) IS NOT NULL),
      'interventions', (SELECT COUNT(*) FROM prepost),
      'pre_intervention_avg', (SELECT ROUND(AVG(pre_ct)::numeric,2) FROM prepost),
      'post_intervention_avg', (SELECT ROUND(AVG(post_ct)::numeric,2) FROM prepost),
      'improved_interventions', (SELECT COUNT(*) FROM prepost WHERE post_ct < pre_ct),
      'recurrence_rate', CASE WHEN (SELECT COUNT(*) FROM mon) > 0
        THEN ROUND(((SELECT COUNT(*) FROM rec)::numeric / (SELECT COUNT(*) FROM mon)) * 100, 1) ELSE 0 END
    ),
    'period', jsonb_build_object('from', _from, 'to', _to)
  ) INTO v;

  RETURN v;
END;
$function$;
CREATE OR REPLACE FUNCTION public.conduct_finding_case(_finding_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _f record; _res jsonb;
BEGIN
  PERFORM public.conduct_require('market_conduct', 'view');
  SELECT f.*, l.name AS entity_name, p.full_name AS owner_name,
         i.code AS investigation_code, c.complaint_number
    INTO _f
    FROM public.conduct_findings f
    LEFT JOIN public.licensees l ON l.id = f.entity_id
    LEFT JOIN public.profiles p ON p.id = f.owner_id
    LEFT JOIN public.conduct_investigations i ON i.id = f.investigation_id
    LEFT JOIN public.complaints c ON c.id = f.complaint_id
   WHERE f.id = _finding_id;
  IF _f IS NULL THEN RAISE EXCEPTION 'Finding not found' USING ERRCODE = 'P0002'; END IF;

  _res := to_jsonb(_f) || jsonb_build_object(
    'source_href', CASE
      WHEN _f.source_type = 'conduct_investigation' THEN '/conduct/investigations/' || _f.source_id
      WHEN _f.source_type = 'complaint' THEN '/complaints/' || _f.source_id
      WHEN _f.source_type = 'conduct_alert' THEN '/conduct/alerts?alert=' || _f.source_id
      ELSE NULL END,
    'entity_href', CASE WHEN _f.entity_id IS NOT NULL THEN '/entities/' || _f.entity_id ELSE NULL END,
    'available_actions', public.conduct_finding_available_actions(_finding_id),
    'evidence', (SELECT coalesce(jsonb_agg(jsonb_build_object(
        'id', e.id, 'title', e.title, 'evidence_type', e.evidence_type,
        'restricted', e.restricted, 'uploaded_at', e.uploaded_at) ORDER BY e.uploaded_at DESC), '[]'::jsonb)
      FROM public.conduct_evidence e WHERE e.finding_id = _finding_id),
    'remediation', (SELECT coalesce(jsonb_agg(jsonb_build_object(
        'id', a.id, 'title', a.title, 'status', a.status, 'due_date', a.due_date,
        'href', '/conduct/actions?action=' || a.id) ORDER BY a.created_at DESC), '[]'::jsonb)
      FROM public.conduct_actions a WHERE a.finding_id = _finding_id)
  );
  RETURN _res;
END; $function$;
CREATE OR REPLACE FUNCTION public.conduct_investigation_available_actions(_investigation_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid := auth.uid();
  _s record;
  _can boolean;
  _blockers jsonb;
  _out jsonb := '[]'::jsonb;
BEGIN
  IF _uid IS NULL THEN RETURN _out; END IF;
  SELECT * INTO _s FROM public.v_conduct_investigation_state WHERE id = _investigation_id;
  IF _s IS NULL THEN RETURN _out; END IF;
  _can := public.conduct_investigation_can_progress(_uid, _investigation_id);
  IF NOT _can OR _s.is_terminal THEN RETURN _out; END IF;
  _blockers := public.conduct_investigation_blockers(_investigation_id);

  IF _s.assigned_to IS NULL THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code', 'ASSIGN_OWNER', 'label', 'Assign investigating officer',
      'variant', 'default', 'enabled', true, 'blocked_reason', NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name', 'assigned_investigator', 'label', 'Investigating officer', 'type', 'user', 'required', true))));
  END IF;

  IF _s.stage = 'INTAKE' THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code', 'RECORD_PLAN', 'label', 'Record scope, legal basis and plan',
      'variant', 'outline', 'enabled', true, 'blocked_reason', NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name', 'scope', 'label', 'Investigation scope', 'type', 'textarea', 'required', true, 'min_length', 20),
        jsonb_build_object('name', 'legal_basis', 'label', 'Legal basis', 'type', 'textarea', 'required', true, 'min_length', 10),
        jsonb_build_object('name', 'investigation_plan', 'label', 'Investigation plan', 'type', 'textarea', 'required', false),
        jsonb_build_object('name', 'due_date', 'label', 'Target completion date', 'type', 'date', 'required', true))));

    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code', 'BEGIN_EVIDENCE', 'label', 'Begin evidence gathering',
      'variant', 'default',
      'enabled', (_blockers = '[]'::jsonb),
      'blocked_reason', CASE WHEN _blockers = '[]'::jsonb THEN NULL
        ELSE 'Owner, scope, legal basis and target date must be recorded first' END,
      'inputs', '[]'::jsonb));
  END IF;

  IF _s.stage = 'EVIDENCE' THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code', 'BEGIN_ANALYSIS', 'label', 'Move to analysis',
      'variant', 'default',
      'enabled', (_s.evidence_count > 0),
      'blocked_reason', CASE WHEN _s.evidence_count > 0 THEN NULL
        ELSE 'Record at least one item of evidence before analysis' END,
      'inputs', jsonb_build_array(
        jsonb_build_object('name', 'note', 'label', 'Analysis entry note', 'type', 'textarea', 'required', false))));
  END IF;

  IF _s.stage = 'ANALYSIS' THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code', 'PROPOSE_OUTCOME', 'label', 'Record proposed outcome',
      'variant', 'default', 'enabled', true, 'blocked_reason', NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name', 'outcome', 'label', 'Proposed outcome', 'type', 'textarea', 'required', true, 'min_length', 20))));
  END IF;

  IF _s.stage = 'PROPOSED_OUTCOME' THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code', 'RETURN_TO_ANALYSIS', 'label', 'Return to analysis',
      'variant', 'outline', 'enabled', true, 'blocked_reason', NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name', 'note', 'label', 'Reason for further analysis', 'type', 'textarea', 'required', true, 'min_length', 10))));
  END IF;

  RETURN _out;
END; $function$;
CREATE OR REPLACE FUNCTION public.conduct_overview()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _res jsonb;
BEGIN
  PERFORM public.conduct_require('market_conduct', 'view');
  SELECT jsonb_build_object(
    'work', jsonb_build_object(
      'open_total', count(*) FILTER (WHERE NOT i.is_terminal),
      'breached', count(*) FILTER (WHERE NOT i.is_terminal AND i.sla_state = 'breached'),
      'due_soon', count(*) FILTER (WHERE NOT i.is_terminal AND i.sla_state = 'due_soon'),
      'unassigned', count(*) FILTER (WHERE NOT i.is_terminal AND i.assigned_to IS NULL),
      'complaints_open', count(*) FILTER (WHERE NOT i.is_terminal AND i.kind = 'COMPLAINT'),
      'alerts_open', count(*) FILTER (WHERE NOT i.is_terminal AND i.kind = 'ALERT'),
      'investigations_open', count(*) FILTER (WHERE NOT i.is_terminal AND i.kind = 'INVESTIGATION'),
      'findings_open', count(*) FILTER (WHERE NOT i.is_terminal AND i.kind = 'FINDING'),
      'remediation_open', count(*) FILTER (WHERE NOT i.is_terminal AND i.kind = 'ACTION')))
    INTO _res
  FROM public.v_conduct_work_items i;

  _res := _res || jsonb_build_object(
    'remediation', (SELECT jsonb_build_object(
        'overdue', count(*) FILTER (WHERE r.is_overdue),
        'under_review', count(*) FILTER (WHERE r.status = 'under_review'),
        'escalated', count(*) FILTER (WHERE r.status = 'escalated'),
        'evidence_outstanding', count(*) FILTER (WHERE NOT r.is_terminal AND r.evidence_status = 'outstanding'))
      FROM public.v_conduct_action_state r),
    'findings', (SELECT jsonb_build_object(
        'confirmed', count(*) FILTER (WHERE f.status = 'confirmed'),
        'under_analysis', count(*) FILTER (WHERE f.status = 'under_analysis'),
        'dismissed', count(*) FILTER (WHERE f.status = 'dismissed'),
        'remediation_required', count(*) FILTER (WHERE f.status = 'remediation_required'))
      FROM public.conduct_findings f),
    'top_entities', (SELECT coalesce(jsonb_agg(t), '[]'::jsonb) FROM (
        SELECT i.entity_id, i.entity_name,
               count(*) AS open_items,
               count(*) FILTER (WHERE i.sla_state = 'breached') AS breached_items,
               '/entities/' || i.entity_id AS entity_href
          FROM public.v_conduct_work_items i
         WHERE NOT i.is_terminal AND i.entity_id IS NOT NULL
         GROUP BY i.entity_id, i.entity_name
         ORDER BY count(*) FILTER (WHERE i.sla_state = 'breached') DESC, count(*) DESC
         LIMIT 10) t));
  RETURN coalesce(_res, '{}'::jsonb);
END; $function$;
CREATE OR REPLACE FUNCTION public.conduct_finding_register_counts(_entity_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _res jsonb;
BEGIN
  PERFORM public.conduct_require('market_conduct', 'view');
  SELECT jsonb_build_object(
    'total_open', count(*) FILTER (WHERE f.status <> 'closed'),
    'awaiting_response', count(*) FILTER (WHERE f.status = 'awaiting_entity_response'),
    'confirmed', count(*) FILTER (WHERE f.status = 'confirmed'),
    'remediation_required', count(*) FILTER (WHERE f.status = 'remediation_required'),
    'high_severity', count(*) FILTER (WHERE f.status <> 'closed' AND f.severity IN ('high','critical')),
    'enforcement_referred', count(*) FILTER (WHERE f.enforcement_referred_at IS NOT NULL),
    'closed', count(*) FILTER (WHERE f.status = 'closed'),
    'by_status', coalesce((SELECT jsonb_object_agg(x.status, x.n) FROM (
        SELECT g.status, count(*) AS n FROM public.conduct_findings g
         WHERE (_entity_id IS NULL OR g.entity_id = _entity_id) GROUP BY g.status) x), '{}'::jsonb))
    INTO _res
  FROM public.conduct_findings f
  WHERE (_entity_id IS NULL OR f.entity_id = _entity_id);
  RETURN coalesce(_res, '{}'::jsonb);
END; $function$;
CREATE OR REPLACE FUNCTION public.dms_can_view_document(_group_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.document_groups g
     WHERE g.id = _group_id
       AND auth.uid() IS NOT NULL
       AND CASE
         -- A disposed document is closed to everyone; only records staff see that it existed.
         WHEN g.disposition_status = 'disposed'
           THEN public.is_super_admin(auth.uid()) OR public.dms_has('manage_retention')
         ELSE
           public.is_super_admin(auth.uid())
           OR g.owner_id = auth.uid()
           OR (public.is_doc_staff(auth.uid())
               AND (COALESCE(g.confidentiality_classification,'entity') IN ('public','entity')
                    OR (g.confidentiality_classification = 'regulator_internal' AND public.dms_has('view_internal'))
                    OR (g.confidentiality_classification IN ('restricted','confidential','legal_privileged')
                        AND public.dms_has('view_restricted')))
               -- Institution scope: inside the officer's institutions, or (no institution yet / whole
               -- register) only with the document right meant for that.
               AND ((g.primary_entity_id IS NOT NULL AND public.can_read_licensee(auth.uid(), g.primary_entity_id))
                    OR (g.primary_entity_id IS NULL AND public.dms_has('view'))
                    OR public.dms_has('bulk_manage')))
           OR (g.primary_entity_id IS NOT NULL
               AND NOT public.is_doc_staff(auth.uid())
               AND COALESCE(g.confidentiality_classification,'entity') IN ('public','entity')
               AND public.can_current_user_access_licensee(g.primary_entity_id, NULL))
       END);
$function$;
CREATE OR REPLACE FUNCTION public.dms_actor_covers_entity(_entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _entity_id IS NOT NULL AND auth.uid() IS NOT NULL AND (
    public.can_current_user_access_licensee(_entity_id, NULL)
    OR (public.is_doc_staff(auth.uid()) AND public.can_read_licensee(auth.uid(), _entity_id)));
$function$;
CREATE OR REPLACE FUNCTION public.dms_staff_reads_source(_user uuid, _entity_type text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF _user IS NULL OR NOT public.is_internal_staff(_user) THEN RETURN false; END IF;
  RETURN CASE
    WHEN _entity_type IN ('application','form_submission','registration')
      THEN public.has_permission(_user,'application_management','view')
    WHEN _entity_type = 'post_license_application'
      THEN public.has_permission(_user,'application_management','view') OR public.has_permission(_user,'license_management','view')
    WHEN _entity_type IN ('return_filing_requirement','return_filing','return')
      THEN public.has_permission(_user,'returns_management','view')
    WHEN _entity_type LIKE 'prudential%'
      THEN public.has_permission(_user,'prudential_supervision','view')
    WHEN _entity_type LIKE 'complaint%'
      THEN public.has_permission(_user,'complaint_management','view')
    WHEN _entity_type LIKE 'examination%' OR _entity_type = 'inspection'
      THEN public.has_permission(_user,'inspection_management','view')
    WHEN _entity_type LIKE 'fp_%' OR _entity_type LIKE 'fit_and_proper%'
      THEN public.has_permission(_user,'fit_and_proper','view')
    WHEN _entity_type LIKE 'enforcement%'
      THEN public.has_permission(_user,'enforcement_management','view')
    ELSE false END;
END $function$;
CREATE OR REPLACE FUNCTION public.entity360_as_of(_entity_id uuid, _as_of timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE u uuid := auth.uid();
BEGIN
  IF u IS NULL OR NOT public.is_internal_staff(u) THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;
  IF NOT public.e360_section_allowed(u,'overview') THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;

  RETURN jsonb_build_object(
    'as_of', _as_of,
    'identity', public.entity360_section(_entity_id,'identity',_as_of,500,0) -> 'rows',
    'business_profile', public.entity360_section(_entity_id,'business_profile',_as_of,500,0) -> 'rows',
    'licences', public.entity360_section(_entity_id,'licences',_as_of,500,0) -> 'rows',
    'ownership', public.entity360_section(_entity_id,'ownership',_as_of,500,0) -> 'rows',
    'relationships', public.entity360_section(_entity_id,'relationships',_as_of,500,0) -> 'rows',
    'governance', public.entity360_section(_entity_id,'governance',_as_of,500,0) -> 'rows'
  );
END;
$function$;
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
$function$;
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
$function$;
CREATE OR REPLACE FUNCTION public.entity360_overview(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  u uuid := auth.uid();
  res jsonb;
  ent record;
BEGIN
  IF u IS NULL OR NOT public.is_internal_staff(u) THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;
  IF NOT public.e360_section_allowed(u, 'overview') THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;

  SELECT l.id, l.name, l.status, l.public_slug, l.systemic_importance,
         s.name AS sector_name, ss.name AS sub_sector_name, c.name AS category_name,
         st.label AS identity_status, ls.label AS lifecycle_stage, l.party_id,
         l.merged_into_entity_id, l.structure_version
    INTO ent
  FROM public.licensees l
  LEFT JOIN public.sectors s ON s.id = l.sector_id
  LEFT JOIN public.sub_sectors ss ON ss.id = l.sub_sector_id
  LEFT JOIN public.categories c ON c.id = l.category_id
  LEFT JOIN public.entity_identity_statuses st ON st.id = l.identity_status_id
  LEFT JOIN public.lifecycle_stages ls ON ls.id = l.lifecycle_stage_id
  WHERE l.id = _entity_id;

  IF ent.id IS NULL THEN
    RETURN jsonb_build_object('found', false);
  END IF;

  res := jsonb_build_object(
    'found', true,
    'entity', jsonb_build_object(
      'id', ent.id, 'name', ent.name, 'status', ent.status,
      'public_slug', ent.public_slug, 'systemic_importance', ent.systemic_importance,
      'sector', ent.sector_name, 'sub_sector', ent.sub_sector_name, 'category', ent.category_name,
      'identity_status', ent.identity_status, 'lifecycle_stage', ent.lifecycle_stage,
      'party_id', ent.party_id, 'merged_into_entity_id', ent.merged_into_entity_id,
      'structure_version', ent.structure_version),
    'sections', (
      SELECT jsonb_object_agg(sec, public.e360_section_allowed(u, sec))
      FROM unnest(ARRAY['identity','licences','ownership','relationships','governance','fit_and_proper',
        'fit_and_proper_evidence','business_profile','prudential','returns','risk','supervision',
        'market_conduct','aml','aml_confidential','resilience','examinations','enforcement',
        'regulatory_requests','documents','correspondence','timeline','provenance']) sec
    )
  );

  IF public.e360_section_allowed(u,'licences') THEN
    res := res || jsonb_build_object('licences', COALESCE((
      SELECT jsonb_agg(jsonb_build_object('id', li.id, 'license_number', li.license_number,
        'license_type', li.license_type, 'status', li.status, 'issued_at', li.issued_at,
        'valid_until', li.valid_until, 'is_primary', el.is_primary,
        'effective_from', el.effective_from, 'effective_to', el.effective_to)
        ORDER BY el.is_primary DESC NULLS LAST, li.issued_at DESC NULLS LAST)
      FROM public.entity_licenses el JOIN public.licenses li ON li.id = el.license_id
      WHERE el.entity_id = _entity_id), '[]'::jsonb));
  END IF;

  IF public.e360_section_allowed(u,'ownership') THEN
    res := res || jsonb_build_object('ownership_summary', (
      SELECT jsonb_build_object('current_holders', count(*),
        'controllers', count(*) FILTER (WHERE oi.is_controller),
        'ubos', count(*) FILTER (WHERE oi.is_ubo))
      FROM public.ownership_interests oi
      WHERE oi.owned_entity_id = _entity_id AND oi.effective_to IS NULL AND oi.superseded_at IS NULL));
    res := res || jsonb_build_object('governance_summary', (
      SELECT jsonb_build_object('current_appointments', count(*),
        'awaiting_approval', count(*) FILTER (WHERE a.regulatory_approval_status IS DISTINCT FROM 'approved'))
      FROM public.entity_appointments a
      WHERE a.entity_id = _entity_id AND a.effective_to IS NULL AND a.superseded_at IS NULL));
  END IF;

  IF public.e360_section_allowed(u,'fit_and_proper') THEN
    res := res || jsonb_build_object('fp_summary', (
      SELECT jsonb_build_object('total', count(*),
        'open', count(*) FILTER (WHERE f.closed_at IS NULL),
        'determined', count(*) FILTER (WHERE f.determined_at IS NOT NULL))
      FROM public.fp_assessments f WHERE f.licensee_id = _entity_id));
  END IF;

  IF public.e360_section_allowed(u,'returns') THEN
    res := res || jsonb_build_object('returns_summary', (
      SELECT jsonb_build_object(
        'obligations', (SELECT count(*) FROM public.entity_reporting_obligations o
                         WHERE o.entity_id = _entity_id AND lower(o.status) = 'active'),
        'filings', count(*),
        'accepted', count(*) FILTER (WHERE lower(rf.status) = 'accepted'),
        'awaiting_review', count(*) FILTER (WHERE lower(rf.status) IN ('submitted','under_review')),
        'overdue', count(*) FILTER (WHERE lower(rf.status) <> 'accepted' AND p.due_date < current_date))
      FROM public.return_filings rf
      LEFT JOIN public.reporting_periods p ON p.id = rf.reporting_period_id
      WHERE rf.entity_id = _entity_id));
  END IF;

  IF public.e360_section_allowed(u,'risk') THEN
    res := res
      || jsonb_build_object('risk', (
        SELECT jsonb_build_object('overall_rating', r.overall_rating, 'risk_score', r.risk_score,
          'assessment_date', r.assessment_date, 'risk_factors', r.risk_factors)
        FROM public.risk_ratings r WHERE r.entity_id = _entity_id
        ORDER BY r.assessment_date DESC NULLS LAST, r.created_at DESC LIMIT 1))
      || jsonb_build_object('risk_score_current', (
        SELECT jsonb_build_object('score', rs.score, 'band', rs.band, 'period_key', rs.period_key,
          'computed_at', rs.computed_at)
        FROM public.entity_risk_scores rs
        WHERE rs.entity_id = _entity_id AND rs.is_current LIMIT 1));
  END IF;

  IF public.e360_section_allowed(u,'supervision') THEN
    res := res || jsonb_build_object('supervision', jsonb_build_object(
      'assignment', (SELECT jsonb_build_object('supervisor_name', a.supervisor_name, 'team', a.team,
          'supervisory_cycle', a.supervisory_cycle, 'cycle_start', a.cycle_start, 'cycle_end', a.cycle_end)
        FROM public.entity_supervision_assignments a
        WHERE a.entity_id = _entity_id AND a.status = 'active' AND a.effective_to IS NULL
        ORDER BY a.effective_from DESC LIMIT 1),
      'plans', (SELECT count(*) FROM public.supervisory_plans sp WHERE sp.entity_id = _entity_id),
      'open_actions', (SELECT count(*) FROM public.supervisory_plan_actions sa
        JOIN public.supervisory_plans sp ON sp.id = sa.plan_id
        WHERE sp.entity_id = _entity_id AND sa.status <> 'completed')));
  END IF;

  IF public.e360_section_allowed(u,'prudential') THEN
    res := res || jsonb_build_object('prudential', jsonb_build_object(
      'assessments', (SELECT count(*) FROM public.prudential_assessments pa WHERE pa.entity_id = _entity_id),
      -- Fix 8: only the current risk-of-record entry, and only for staff who may read it.
      'latest_rating', (SELECT r.overall_rating FROM public.prudential_risk_of_record r
        WHERE r.entity_id = _entity_id AND r.is_current
          AND public.prudential_risk_of_record_can_read(u, _entity_id)),
      'metrics_reported', (SELECT count(DISTINCT mv.regulatory_metric_id)
        FROM public.return_metric_values mv WHERE mv.entity_id = _entity_id)));
  END IF;

  IF public.e360_section_allowed(u,'market_conduct') THEN
    res := res || jsonb_build_object('market_conduct', jsonb_build_object(
      'complaints', (SELECT count(*) FROM public.complaints c WHERE c.licensee_id = _entity_id),
      'open_complaints', (SELECT count(*) FROM public.complaints c
        WHERE c.licensee_id = _entity_id AND c.closed_at IS NULL),
      'alerts_open', (SELECT count(*) FROM public.conduct_alerts ca
        WHERE ca.licensee_id = _entity_id AND ca.closed_at IS NULL)));
  END IF;

  -- EPIC 4 / AML hardening: the legacy AML block is retired here exactly as it
  -- already is in entity360_section(). It read `aml_assessments` and
  -- `aml_findings` -- historical stores, the second of which no longer exists,
  -- so the overview raised `relation does not exist` for every user allowed the
  -- AML section. AML truth for an entity is served solely by aml_entity_panel()
  -- over the canonical supervisory spine.

  IF public.e360_section_allowed(u,'resilience') THEN
    res := res || jsonb_build_object('resilience', jsonb_build_object(
      'arrangements', (SELECT count(*) FROM public.resilience_arrangements ra
        WHERE ra.entity_id = _entity_id AND ra.status = 'active'),
      'critical_providers', (SELECT count(*) FROM public.resilience_arrangements ra
        WHERE ra.entity_id = _entity_id AND ra.criticality = 'critical' AND ra.status = 'active'),
      'open_incidents', (SELECT count(*) FROM public.resilience_incidents ri
        WHERE ri.entity_id = _entity_id AND ri.status <> 'closed')));
  END IF;

  -- Examination figures follow the examination and finding read rules: only examinations the caller
  -- may read for this institution, and only findings the caller may open (DEF-E3-188).
  IF public.e360_section_allowed(u,'examinations') AND public.can_read_examination(u, _entity_id) THEN
    res := res || jsonb_build_object('examinations', jsonb_build_object(
      'total', (SELECT count(*) FROM public.examinations e WHERE e.entity_id = _entity_id
        AND public.can_read_examination_in_domain(u, e.entity_id, e.domain_code)),
      'in_progress', (SELECT count(*) FROM public.examinations e
        WHERE e.entity_id = _entity_id AND e.closed_at IS NULL
        AND public.can_read_examination_in_domain(u, e.entity_id, e.domain_code)),
      'open_findings', (SELECT count(*) FROM public.supervisory_finding sf
        JOIN public.examinations e ON e.id = sf.examination_id
        WHERE e.entity_id = _entity_id
          AND public.can_read_examination_in_domain(u, e.entity_id, e.domain_code)
          AND public.supervisory_finding_can_read(sf) AND public.supervisory_finding_entity_scope_allows(u, sf.entity_id, sf.domain_code)
          AND lower(coalesce(sf.status,'')) NOT IN ('closed','withdrawn','superseded'))));
  END IF;

  IF public.e360_section_allowed(u,'enforcement') THEN
    res := res || jsonb_build_object('enforcement', jsonb_build_object(
      'total', (SELECT count(*) FROM public.enforcement_actions ea WHERE ea.entity_id = _entity_id),
      'open', (SELECT count(*) FROM public.enforcement_actions ea
        WHERE ea.entity_id = _entity_id AND ea.closed_at IS NULL)));
  END IF;

  IF public.e360_section_allowed(u,'regulatory_requests') THEN
    res := res || jsonb_build_object('regulatory_requests', jsonb_build_object(
      'total', (SELECT count(*) FROM public.regulatory_requests rr WHERE rr.entity_id = _entity_id),
      'open', (SELECT count(*) FROM public.regulatory_requests rr
        WHERE rr.entity_id = _entity_id AND rr.closed_at IS NULL),
      'change_sets_pending', (SELECT count(*) FROM public.entity_change_sets cs
        WHERE cs.entity_id = _entity_id AND cs.status NOT IN ('applied','rejected'))));
  END IF;

  RETURN res;
END;
$function$;
CREATE OR REPLACE FUNCTION public.entity360_section(_entity_id uuid, _section text, _as_of timestamp with time zone DEFAULT NULL::timestamp with time zone, _limit integer DEFAULT 100, _offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  u uuid := auth.uid();
  lim int := LEAST(GREATEST(COALESCE(_limit,100),1), 500);
  off int := GREATEST(COALESCE(_offset,0),0);
  asof timestamptz := COALESCE(_as_of, now());
  rows jsonb := '[]'::jsonb;
BEGIN
  IF u IS NULL OR NOT public.is_internal_staff(u) THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;
  IF NOT public.e360_section_allowed(u, _section) THEN
    RETURN jsonb_build_object('section', _section, 'allowed', false, 'rows', '[]'::jsonb);
  END IF;

  IF _section = 'identity' THEN
    rows := COALESCE((SELECT jsonb_agg(x ORDER BY x->>'is_primary' DESC) FROM (
      SELECT jsonb_build_object('id', i.id, 'type', it.label, 'value', i.identifier_value,
        'normalized_value', i.normalized_value, 'scope', i.uniqueness_scope,
        'verification_status', i.verification_status, 'is_primary', i.is_primary,
        'effective_from', i.effective_from, 'effective_to', i.effective_to) AS x
      FROM public.entity_identifiers i
      LEFT JOIN public.entity_identifier_types it ON it.id = i.identifier_type_id
      WHERE i.entity_id = _entity_id
        AND (_as_of IS NULL OR (i.effective_from <= asof AND (i.effective_to IS NULL OR i.effective_to > asof)))
      LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'business_profile' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', f.id, 'concept', dc.name, 'concept_key', dc.code,
        'value', COALESCE(f.value_text, f.value_number::text, f.value_date::text,
                          f.value_datetime::text, f.value_boolean::text, f.value_json::text),
        'valid_from', f.valid_from, 'valid_to', f.valid_to,
        'approval_status', f.approval_status, 'verified_at', f.verified_at) AS x
      FROM public.entity_facts f
      LEFT JOIN public.data_concepts dc ON dc.id = f.data_concept_id
      WHERE f.entity_id = _entity_id AND f.superseded_at IS NULL
        AND (_as_of IS NULL OR (f.valid_from <= asof AND (f.valid_to IS NULL OR f.valid_to > asof)))
      ORDER BY dc.name LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'licences' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', li.id, 'license_number', li.license_number,
        'license_type', li.license_type, 'status', li.status, 'issued_at', li.issued_at,
        'valid_from', li.valid_from, 'valid_until', li.valid_until,
        'is_primary', el.is_primary, 'effective_from', el.effective_from,
        'effective_to', el.effective_to, 'source', el.source) AS x
      FROM public.entity_licenses el JOIN public.licenses li ON li.id = el.license_id
      WHERE el.entity_id = _entity_id
        AND (_as_of IS NULL OR (el.effective_from <= asof AND (el.effective_to IS NULL OR el.effective_to > asof)))
      ORDER BY el.is_primary DESC NULLS LAST, li.issued_at DESC NULLS LAST
      LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'ownership' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', oi.id, 'owner_party_id', oi.owner_party_id,
        'owner_name', p.display_name, 'owner_kind', p.party_kind,
        'economic_interest_percentage', oi.economic_interest_percentage,
        'voting_rights_percentage', oi.voting_rights_percentage,
        'beneficial_interest_percentage', oi.beneficial_interest_percentage,
        'is_direct', oi.is_direct, 'is_controller', oi.is_controller,
        'recorded_ubo', oi.is_ubo,
        'ownership_type', ot.label,
        'owner_entity_id', lo.id,
        'source', CASE WHEN oi.source_change_set_id IS NOT NULL THEN 'Governed change set'
                       WHEN oi.source_submission_id IS NOT NULL THEN 'Regulatory submission'
                       ELSE 'Regulator record' END,
        'approval_status', oi.approval_status, 'valid_from', oi.effective_from,
        'valid_to', oi.effective_to) AS x
      FROM public.ownership_interests oi
      LEFT JOIN public.ownership_types ot ON ot.id = oi.ownership_type_id
      LEFT JOIN public.licensees lo ON lo.party_id = oi.owner_party_id
      LEFT JOIN public.parties p ON p.id = oi.owner_party_id
      WHERE oi.owned_entity_id = _entity_id
        AND (_as_of IS NULL
             OR (oi.effective_from <= asof
                 AND (oi.effective_to IS NULL OR oi.effective_to > asof)
                 AND (oi.superseded_at IS NULL OR oi.superseded_at > asof)))
      ORDER BY oi.economic_interest_percentage DESC NULLS LAST
      LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'relationships' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', r.id,
        'related_party_id', CASE WHEN r.source_party_id = e.ep THEN r.target_party_id ELSE r.source_party_id END,
        'related_entity_name', CASE WHEN r.source_party_id = e.ep THEN COALESCE(lt.name, pt.display_name)
                                    ELSE COALESCE(ls.name, ps.display_name) END,
        'related_party_kind', CASE WHEN r.source_party_id = e.ep THEN pt.party_kind ELSE ps.party_kind END,
        'related_entity_id', CASE WHEN r.source_party_id = e.ep THEN lt.id ELSE ls.id END,
        'relationship_type', CASE WHEN r.source_party_id = e.ep THEN rt.label ELSE COALESCE(irt.label, rt.label) END,
        'relationship_key', CASE WHEN r.source_party_id = e.ep THEN rt.key ELSE COALESCE(irt.key, rt.key) END,
        'perspective', CASE WHEN r.source_party_id = e.ep THEN 'DIRECT' ELSE 'INVERSE' END,
        'status', r.status, 'valid_from', r.effective_from, 'valid_to', r.effective_to,
        'source', CASE WHEN r.source_change_set_id IS NOT NULL THEN 'Governed change set'
                       WHEN r.source_submission_id IS NOT NULL THEN 'Regulatory submission'
                       ELSE 'Regulator record' END) AS x
      FROM public.party_relationships r
      CROSS JOIN (SELECT party_id AS ep FROM public.licensees WHERE id = _entity_id) e
      JOIN public.relationship_types rt ON rt.id = r.relationship_type_id
      LEFT JOIN public.relationship_types irt ON irt.id = rt.inverse_relationship_type_id
      LEFT JOIN public.parties ps ON ps.id = r.source_party_id
      LEFT JOIN public.parties pt ON pt.id = r.target_party_id
      LEFT JOIN public.licensees ls ON ls.party_id = r.source_party_id
      LEFT JOIN public.licensees lt ON lt.party_id = r.target_party_id
      WHERE r.superseded_at IS NULL
        AND (r.entity_id = _entity_id OR r.source_party_id = e.ep OR r.target_party_id = e.ep)
        AND (_as_of IS NULL
             OR (r.effective_from <= asof
                 AND (r.effective_to IS NULL OR r.effective_to > asof)
                 AND (r.superseded_at IS NULL OR r.superseded_at > asof)))
      ORDER BY r.effective_from DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'governance' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', a.id, 'person_party_id', a.person_party_id,
        'person_name', p.display_name, 'role', rt.label, 'role_key', rt.key,
        'is_executive', a.is_executive, 'status', a.status,
        'regulatory_approval_status', a.regulatory_approval_status,
        'appointment_date', a.appointment_date, 'effective_from', a.effective_from,
        'effective_to', a.effective_to, 'fp_individual_id', a.fp_individual_id) AS x
      FROM public.entity_appointments a
      LEFT JOIN public.parties p ON p.id = a.person_party_id
      LEFT JOIN public.role_types rt ON rt.id = a.role_type_id
      WHERE a.entity_id = _entity_id
        AND (_as_of IS NULL
             OR (a.effective_from <= asof
                 AND (a.effective_to IS NULL OR a.effective_to > asof)
                 AND (a.superseded_at IS NULL OR a.superseded_at > asof)))
      ORDER BY a.effective_from DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'fit_and_proper' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', f.id, 'individual_name', ind.full_name,
        'assessment_type', f.assessment_type, 'status', f.status, 'pq_state', f.pq_state,
        'submitted_at', f.submitted_at, 'determined_at', f.determined_at,
        'closed_at', f.closed_at) AS x
      FROM public.fp_assessments f
      LEFT JOIN public.fp_individuals ind ON ind.id = f.individual_id
      WHERE f.licensee_id = _entity_id
      ORDER BY f.submitted_at DESC NULLS LAST LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'returns' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', rf.id, 'filing_reference', rf.filing_reference,
        'status', rf.status, 'period_label', p.period_label, 'due_date', p.due_date,
        'submitted_at', rf.submitted_at, 'accepted_at', rf.accepted_at,
        'version', rf.current_version_number, 'return_definition_id', rf.return_definition_id) AS x
      FROM public.return_filings rf
      LEFT JOIN public.reporting_periods p ON p.id = rf.reporting_period_id
      WHERE rf.entity_id = _entity_id
      ORDER BY p.due_date DESC NULLS LAST LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'risk' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', r.id, 'overall_rating', r.overall_rating,
        'risk_score', r.risk_score, 'assessment_date', r.assessment_date,
        'risk_factors', r.risk_factors, 'mitigation_measures', r.mitigation_measures) AS x
      FROM public.risk_ratings r WHERE r.entity_id = _entity_id
      ORDER BY r.assessment_date DESC NULLS LAST LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'supervision' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', sp.id, 'status', sp.status,
        'approval_status', sp.approval_status, 'created_from', sp.created_from,
        'created_at', sp.created_at,
        'open_actions', (SELECT count(*) FROM public.supervisory_plan_actions sa
          WHERE sa.plan_id = sp.id AND sa.status <> 'completed')) AS x
      FROM public.supervisory_plans sp WHERE sp.entity_id = _entity_id
      ORDER BY sp.created_at DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'prudential' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', pa.id, 'period_start', pa.period_start,
        'period_end', pa.period_end, 'overall_rating', pa.overall_rating,
        'status', pa.status, 'conclusion', pa.conclusion, 'approved_at', pa.approved_at) AS x
      FROM public.prudential_assessments pa WHERE pa.entity_id = _entity_id
      ORDER BY pa.period_end DESC NULLS LAST LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'market_conduct' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', c.id, 'complaint_number', c.complaint_number,
        'subject', c.subject, 'status', c.status, 'severity', c.severity,
        'created_at', c.created_at, 'closed_at', c.closed_at, 'sla_due_at', c.sla_due_at) AS x
      FROM public.complaints c WHERE c.licensee_id = _entity_id
      ORDER BY c.created_at DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'aml' THEN
    -- EPIC 4 / W3: the legacy AML block is retired. AML truth is served solely by
    -- aml_entity_panel() over the canonical spine; this branch returns no rows so
    -- no second, divergent AML view can be rendered.
    rows := '[]'::jsonb;

  ELSIF _section = 'resilience' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('kind', 'arrangement', 'id', ra.id,
        'arrangement_type', ra.arrangement_type, 'provider_name', ra.provider_name,
        'criticality', ra.criticality, 'status', ra.status,
        'effective_from', ra.effective_from, 'last_assessed_at', ra.last_assessed_at) AS x,
        ra.created_at AS ord
      FROM public.resilience_arrangements ra WHERE ra.entity_id = _entity_id
      UNION ALL
      SELECT jsonb_build_object('kind', 'incident', 'id', ri.id, 'reference', ri.reference,
        'incident_type', ri.incident_type, 'severity', ri.severity,
        'occurred_at', ri.occurred_at, 'resolved_at', ri.resolved_at,
        'status', ri.status, 'summary', ri.summary), ri.created_at
      FROM public.resilience_incidents ri WHERE ri.entity_id = _entity_id
      ORDER BY ord DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'examinations' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', e.id, 'reference', e.reference, 'title', e.title,
        'examination_type', e.examination_type, 'stage', e.stage, 'risk_rating', e.risk_rating,
        'fieldwork_start', e.fieldwork_start, 'fieldwork_end', e.fieldwork_end,
        'closed_at', e.closed_at,
        'open_findings', (SELECT count(*) FROM public.supervisory_finding sf
          WHERE sf.examination_id = e.id
            AND public.supervisory_finding_can_read(sf) AND public.supervisory_finding_entity_scope_allows(u, sf.entity_id, sf.domain_code)
            AND lower(coalesce(sf.status,'')) NOT IN ('closed','withdrawn','superseded'))) AS x
      FROM public.examinations e WHERE e.entity_id = _entity_id
        -- only examinations the caller may read for this institution (DEF-E3-188)
        AND public.can_read_examination_in_domain(u, e.entity_id, e.domain_code)
      ORDER BY e.created_at DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'enforcement' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', ea.id, 'case_number', ea.case_number,
        'enforcement_type', ea.enforcement_type, 'status', ea.status,
        'date_opened', ea.date_opened, 'penalty_amount', ea.penalty_amount,
        'decision_outcome', ea.decision_outcome, 'closed_at', ea.closed_at) AS x
      FROM public.enforcement_actions ea WHERE ea.entity_id = _entity_id
      ORDER BY ea.date_opened DESC NULLS LAST LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'regulatory_requests' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', rr.id, 'request_number', rr.request_number,
        'status', rr.status, 'priority', rr.priority, 'summary', rr.summary,
        'submitted_at', rr.submitted_at, 'decided_at', rr.decided_at,
        'closed_at', rr.closed_at, 'change_set_id', rr.change_set_id) AS x
      FROM public.regulatory_requests rr WHERE rr.entity_id = _entity_id
      ORDER BY rr.created_at DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'correspondence' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', t.id, 'reference', t.reference, 'subject', t.subject,
        'channel', t.channel, 'direction', t.direction, 'status', t.status,
        'received_at', t.received_at, 'due_at', t.due_at, 'closed_at', t.closed_at) AS x
      FROM public.correspondence_threads t WHERE t.licensee_id = _entity_id
      ORDER BY COALESCE(t.last_message_at, t.created_at) DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'documents' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', d.id, 'file_name', d.file_name,
        'file_path', d.file_path, 'file_size', d.file_size, 'mime_type', d.mime_type,
        'uploaded_at', d.created_at) AS x
      FROM public.documents d
      WHERE d.entity_id = _entity_id
        AND (_as_of IS NULL OR d.created_at <= asof)
      ORDER BY d.created_at DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'provenance' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', cs.id, 'change_set_number', cs.change_set_number,
        'origin_type', cs.origin_type, 'status', cs.status, 'summary', cs.summary,
        'effective_date', cs.effective_date, 'submitted_at', cs.submitted_at,
        'approved_at', cs.approved_at, 'applied_at', cs.applied_at) AS x
      FROM public.entity_change_sets cs WHERE cs.entity_id = _entity_id
      ORDER BY cs.created_at DESC LIMIT lim OFFSET off) s), '[]'::jsonb);
  END IF;

  RETURN jsonb_build_object('section', _section, 'allowed', true,
    'as_of', _as_of, 'limit', lim, 'offset', off, 'rows', rows);
END;
$function$;
CREATE OR REPLACE FUNCTION public.conduct_supervision_timeline(_entity_id uuid, _from date DEFAULT ((CURRENT_DATE - '2 years'::interval))::date, _to date DEFAULT CURRENT_DATE)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE res jsonb;
BEGIN
  IF NOT public.can_view_conduct_intelligence() THEN
    RAISE EXCEPTION 'Not authorised to view conduct supervision data';
  END IF;

  SELECT COALESCE(jsonb_agg(x ORDER BY x->>'occurred_at'), '[]'::jsonb) INTO res
  FROM (
    SELECT jsonb_build_object('kind','complaint','id',c.id,'ref',c.complaint_number,'label',c.subject,
      'severity',c.severity,'status',c.status,'occurred_at',c.created_at,'ended_at',COALESCE(c.closed_at,c.resolved_at),
      'href','/complaints/'||c.id) x
    FROM public.complaints c
    WHERE c.licensee_id = _entity_id AND c.created_at::date BETWEEN _from AND _to
    UNION ALL
    SELECT jsonb_build_object('kind','investigation','id',i.id,'ref',i.code,'label',i.allegation,
      'severity',i.severity,'status',i.status,'occurred_at',i.created_at,'ended_at',i.closed_at,
      'href','/conduct/investigations/'||i.id)
    FROM public.conduct_investigations i
    WHERE i.licensee_id = _entity_id AND i.created_at::date BETWEEN _from AND _to
    UNION ALL
    SELECT jsonb_build_object('kind','enforcement','id',e.id,'ref',e.case_number,'label',COALESCE(e.enforcement_type,'Enforcement action'),
      'severity',NULL,'status',e.status,'occurred_at',e.date_opened,'ended_at',COALESCE(e.resolution_date::timestamptz,e.closed_at),
      'href','/enforcement/'||e.id)
    FROM public.enforcement_actions e
    WHERE e.entity_id = _entity_id AND e.date_opened::date BETWEEN _from AND _to
    UNION ALL
    SELECT jsonb_build_object('kind','monitoring','id',r.id,'ref',COALESCE(mr.name,'Monitoring rule'),'label',
      COALESCE(mr.name,'Monitoring rule') || ' triggered','severity',NULL,'status',
      CASE WHEN r.matched THEN 'triggered' ELSE 'clear' END,'occurred_at',r.evaluated_at,'ended_at',NULL,
      'href','/conduct/entities/'||_entity_id)
    FROM public.conduct_monitoring_results r
    LEFT JOIN public.conduct_monitoring_rules mr ON mr.id = r.rule_id
    WHERE r.entity_id = _entity_id AND r.matched AND r.evaluated_at::date BETWEEN _from AND _to
    UNION ALL
    SELECT jsonb_build_object('kind','annotation','id',a.id,'ref','Note','label',a.label,'severity',NULL,
      'status',NULL,'occurred_at',a.event_date::timestamptz,'ended_at',NULL,'note',a.note,'href',NULL)
    FROM public.conduct_supervision_annotations a
    WHERE a.licensee_id = _entity_id AND a.event_date BETWEEN _from AND _to
  ) s;

  RETURN res;
END;
$function$;
CREATE OR REPLACE FUNCTION public.decide_return_edit_request(_request_id uuid, _decision text, _comment text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_req public.return_edit_requests%ROWTYPE;
  v_return public.returns_filed%ROWTYPE;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('error','Not authenticated','code','UNAUTHORIZED','http',401);
  END IF;
  IF NOT (has_role(v_uid,'super_admin') OR has_role(v_uid,'admin') OR has_role(v_uid,'supervisor')) THEN
    RETURN jsonb_build_object('error','Only regulators can decide edit requests','code','FORBIDDEN','http',403);
  END IF;
  IF _decision NOT IN ('allowed','denied') THEN
    RETURN jsonb_build_object('error','Decision must be allowed or denied','code','BAD_REQUEST','http',400);
  END IF;

  SELECT * INTO v_req FROM public.return_edit_requests WHERE id = _request_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Request not found','code','NOT_FOUND','http',404);
  END IF;
  IF v_req.status <> 'pending' THEN
    RETURN jsonb_build_object('error','Request has already been decided','code','ALREADY_DECIDED','http',409);
  END IF;

  SELECT * INTO v_return FROM public.returns_filed WHERE id = v_req.return_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Return not found','code','NOT_FOUND','http',404);
  END IF;

  UPDATE public.return_edit_requests
  SET status = _decision,
      decided_by = v_uid,
      decision_comment = nullif(btrim(coalesce(_comment,'')), ''),
      decided_at = now()
  WHERE id = _request_id;

  IF _decision = 'allowed' THEN
    -- Move return to TBR and open a return_requests row so the existing
    -- TBR/resubmit-return path works unchanged.
    UPDATE public.returns_filed
    SET workflow_status = 'TBR', updated_by = v_uid
    WHERE id = v_req.return_id;

    BEGIN
      INSERT INTO public.return_requests(return_id, reasons, status, requested_by)
      VALUES (v_req.return_id, v_req.reason, 'active', v_req.requested_by);
    EXCEPTION WHEN OTHERS THEN NULL;
    END;

    BEGIN
      INSERT INTO public.return_audit_log(return_id, action, previous_status, new_status, comments, performed_by, created_at)
      VALUES (v_req.return_id, 'edit_request_allowed', v_return.workflow_status, 'TBR', nullif(btrim(coalesce(_comment,'')), ''), v_uid, now());
    EXCEPTION WHEN OTHERS THEN NULL;
    END;
  ELSE
    BEGIN
      INSERT INTO public.return_audit_log(return_id, action, previous_status, new_status, comments, performed_by, created_at)
      VALUES (v_req.return_id, 'edit_request_denied', v_return.workflow_status, v_return.workflow_status, nullif(btrim(coalesce(_comment,'')), ''), v_uid, now());
    EXCEPTION WHEN OTHERS THEN NULL;
    END;
  END IF;

  RETURN jsonb_build_object('ok', true, 'decision', _decision, 'return_id', v_req.return_id);
END $function$;
CREATE OR REPLACE FUNCTION public.conduct_supervision_unresolved_risks(_entity_id uuid DEFAULT NULL::uuid, _sector_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE ents uuid[]; res jsonb;
BEGIN
  IF NOT public.can_view_conduct_intelligence() THEN
    RAISE EXCEPTION 'Not authorised to view conduct supervision data';
  END IF;

  SELECT COALESCE(array_agg(l.id), ARRAY[]::uuid[]) INTO ents
  FROM public.licensees l
  WHERE (_entity_id IS NULL OR l.id = _entity_id)
    AND (_sector_id IS NULL OR l.sector_id = _sector_id);

  SELECT COALESCE(jsonb_agg(x ORDER BY x->>'severity', x->>'entity'), '[]'::jsonb) INTO res
  FROM (
    -- repeated monitoring triggers without an escalation / open action
    SELECT jsonb_build_object(
      'reason_code','repeat_monitoring_no_escalation',
      'reason','Monitoring rules triggered ' || COUNT(*) || ' times in 180 days with no open supervisory action',
      'severity','high','entity', l.name, 'entity_id', l.id,
      'target_href','/conduct/entities/'||l.id, 'occurred_at', MAX(r.evaluated_at)
    ) x
    FROM public.conduct_monitoring_results r
    JOIN public.licensees l ON l.id = r.entity_id
    WHERE r.entity_id = ANY(ents) AND r.matched
      AND r.evaluated_at >= now() - INTERVAL '180 days'
      AND NOT EXISTS (
        SELECT 1 FROM public.conduct_actions a
        WHERE a.entity_id = l.id AND a.closed_at IS NULL
          AND a.created_at >= now() - INTERVAL '180 days'
      )
    GROUP BY l.id, l.name
    HAVING COUNT(*) >= 2

    UNION ALL
    -- enforcement compliance overdue
    SELECT jsonb_build_object(
      'reason_code','enforcement_compliance_overdue',
      'reason','Enforcement action ' || COALESCE(e.case_number,'') || ' opened ' ||
               (CURRENT_DATE - e.date_opened::date) || ' days ago without recorded compliance',
      'severity','critical','entity', l.name, 'entity_id', l.id,
      'target_href','/enforcement/'||e.id, 'occurred_at', e.date_opened
    )
    FROM public.enforcement_actions e
    JOIN public.licensees l ON l.id = e.entity_id
    WHERE e.entity_id = ANY(ents)
      AND e.resolution_date IS NULL AND e.closed_at IS NULL
      AND COALESCE(e.status,'') NOT IN ('closed','resolved','complied','completed','withdrawn')
      AND e.date_opened::date < CURRENT_DATE - 90

    UNION ALL
    -- open investigation past due date
    SELECT jsonb_build_object(
      'reason_code','investigation_overdue',
      'reason','Investigation ' || COALESCE(i.code,'') || ' is open and past its due date',
      'severity','high','entity', l.name, 'entity_id', l.id,
      'target_href','/conduct/investigations/'||i.id, 'occurred_at', i.created_at
    )
    FROM public.conduct_investigations i
    JOIN public.licensees l ON l.id = i.licensee_id
    WHERE i.licensee_id = ANY(ents)
      AND i.closed_at IS NULL AND i.due_date IS NOT NULL AND i.due_date < CURRENT_DATE

    UNION ALL
    -- risk band deteriorated with no supervisory action since
    SELECT jsonb_build_object(
      'reason_code','risk_band_rise_no_action',
      'reason','Conduct risk band is ' || COALESCE(s.band,'unknown') || ' with no supervisory action recorded since scoring',
      'severity','medium','entity', l.name, 'entity_id', l.id,
      'target_href','/conduct/entities/'||l.id, 'occurred_at', s.computed_at
    )
    FROM public.entity_risk_scores s
    JOIN public.licensees l ON l.id = s.entity_id
    WHERE s.entity_id = ANY(ents) AND s.is_current
      AND LOWER(COALESCE(s.band,'')) IN ('high','critical','severe')
      AND NOT EXISTS (
        SELECT 1 FROM public.conduct_actions a
        WHERE a.entity_id = l.id AND a.created_at >= s.computed_at
      )
  ) q;

  RETURN res;
END;
$function$;
CREATE OR REPLACE FUNCTION public.correspondence_case_readable(_source_type text, _source_id uuid, _user_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_type text := lower(COALESCE(_source_type, ''));
BEGIN
  IF _source_id IS NULL THEN
    RETURN true; -- nothing linked; thread-level visibility governs
  END IF;
  IF _user_id IS NULL THEN RETURN false; END IF;

  IF v_type IN ('application', 'applications', 'registration', 'rfi', 'application_rfi') THEN
    RETURN public.can_read_application(_user_id, _source_id);
  ELSIF v_type IN ('complaint', 'complaints') THEN
    RETURN public.has_complaint_perm(_user_id, 'view')
        OR EXISTS (SELECT 1 FROM public.complaints c WHERE c.id = _source_id);
  ELSIF v_type IN ('return', 'returns', 'compliance_return') THEN
    RETURN public.can_read_return_filed(_user_id, _source_id);
  ELSIF v_type IN ('enforcement', 'enforcement_action', 'enforcement_case') THEN
    RETURN public.can_read_enforcement(_user_id, _source_id);
  ELSIF v_type IN ('inspection', 'inspections') THEN
    RETURN public.can_read_inspection(_user_id, _source_id);
  ELSIF v_type IN ('licensee', 'entity') THEN
    RETURN public.can_read_licensee(_user_id, _source_id);
  ELSIF v_type IN ('license', 'licence') THEN
    RETURN public.can_read_license(_user_id, _source_id);
  END IF;

  -- Unknown source types fall back to staff-only access
  RETURN public.is_internal_staff(_user_id);
EXCEPTION WHEN others THEN
  RETURN public.is_internal_staff(_user_id);
END;
$function$;
CREATE OR REPLACE FUNCTION public.entity_structure_can_view(_entity_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN RETURN false; END IF;
  RETURN (
    public.sec_is_internal_user(v_uid)
    AND (
      public.has_permission(v_uid,'entity_membership','view')
      OR public.has_permission(v_uid,'license_management','view')
    )
  ) OR EXISTS (
    SELECT 1 FROM public.entity_user_memberships m
    WHERE m.user_id = v_uid
      AND m.entity_id = _entity_id
      AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)
  );
END $function$;
CREATE OR REPLACE FUNCTION public.entity_ubo_resolve(_entity_id uuid, _as_of date DEFAULT CURRENT_DATE, _max_depth integer DEFAULT 10, _max_nodes integer DEFAULT 300)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid(); v_reg uuid; v_pol jsonb; v_p jsonb; v_net jsonb;
  v_ubos jsonb; v_unres jsonb; v_ot numeric; v_vt numeric; v_ctrl boolean;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE='42501'; END IF;
  IF _max_depth IS NULL OR _max_depth < 1 OR _max_depth > 25 THEN
    RAISE EXCEPTION 'INVALID_DEPTH_LIMIT' USING ERRCODE='22023';
  END IF;
  IF _max_nodes IS NULL OR _max_nodes < 1 OR _max_nodes > 1000 THEN
    RAISE EXCEPTION 'INVALID_NODE_LIMIT' USING ERRCODE='22023';
  END IF;
  IF NOT (public.is_super_admin(uid) OR public.has_permission(uid,'entity_structure','view')) THEN
    RAISE EXCEPTION 'PERMISSION_DENIED' USING ERRCODE='42501';
  END IF;
  v_reg := public.entity_reporting_regulator(_entity_id);
  IF NOT public.regulatory_scope_allows(uid,'entity_structure','view', v_reg, NULL, NULL, _entity_id, NULL) THEN
    RAISE EXCEPTION 'REGULATOR_SCOPE_DENIED' USING ERRCODE='42501';
  END IF;

  v_pol := public.ubo_policy_resolve(v_reg, COALESCE(_as_of, CURRENT_DATE));
  IF v_pol->>'status' <> 'RESOLVED' THEN
    RETURN jsonb_build_object('status','CONFIGURATION_REQUIRED','entity_id',_entity_id,
      'regulator_id', v_reg, 'as_of', COALESCE(_as_of, CURRENT_DATE),
      'reason','UBO_POLICY_NOT_CONFIGURED','policy', NULL,
      'ubos','[]'::jsonb,'unresolved','[]'::jsonb);
  END IF;
  v_p := v_pol->'policy';
  v_ot := (v_p->>'ownership_threshold')::numeric;
  v_vt := (v_p->>'voting_threshold')::numeric;
  v_ctrl := (v_p->>'control_test_enabled')::boolean;

  v_net := public.entity_ownership_network_core(_entity_id, COALESCE(_as_of, CURRENT_DATE), _max_depth, _max_nodes, uid);

  -- A natural person is a COMPLETE terminal owner, but termination alone never
  -- qualifies anyone as a UBO: qualification is governed by the policy only.
  SELECT COALESCE(jsonb_agg(x ORDER BY ord DESC, pid), '[]'::jsonb) INTO v_ubos FROM (
    SELECT (n->>'party_id')::uuid pid,
           COALESCE((n->>'economic_percentage')::numeric,0) ord,
           n || jsonb_build_object('qualification_reasons', r.reasons,
                                   'path_metadata', r.meta) AS x
      FROM jsonb_array_elements(v_net->'nodes') n
      CROSS JOIN LATERAL (
        SELECT (CASE WHEN COALESCE((n->>'economic_percentage')::numeric,0) >= v_ot
                     THEN jsonb_build_array('ECONOMIC_THRESHOLD') ELSE '[]'::jsonb END
             || CASE WHEN COALESCE((n->>'voting_percentage')::numeric,0) >= v_vt
                     THEN jsonb_build_array('VOTING_THRESHOLD') ELSE '[]'::jsonb END
             || CASE WHEN v_ctrl AND COALESCE((n->>'controller_on_path')::boolean,false)
                     THEN jsonb_build_array('CONTROL_DETERMINATION') ELSE '[]'::jsonb END
               ) AS reasons,
               (CASE WHEN COALESCE((n->>'is_natural_person')::boolean,false)
                       AND COALESCE((n->>'terminal')::boolean,false)
                     THEN jsonb_build_array('NATURAL_PERSON_TERMINATION') ELSE '[]'::jsonb END
               ) AS meta) r
     WHERE jsonb_array_length(r.reasons) > 0
  ) s;

  SELECT COALESCE(jsonb_agg(x ORDER BY pid), '[]'::jsonb) INTO v_unres FROM (
    SELECT (n->>'party_id')::uuid pid,
      jsonb_build_object('party_id', n->'party_id', 'display_name', n->'display_name',
        'party_kind', n->'party_kind', 'min_depth', n->'min_depth',
        'economic_percentage', n->'economic_percentage',
        'reason', CASE
          WHEN COALESCE((n->>'is_legal_arrangement')::boolean,false) THEN 'TRUST_LEGAL_ARRANGEMENT'
          WHEN COALESCE((n->>'is_regulated')::boolean,false) THEN 'NO_UPSTREAM_DATA'
          ELSE 'FOREIGN_UNIDENTIFIED' END) AS x
      FROM jsonb_array_elements(v_net->'nodes') n
     WHERE COALESCE((n->>'terminal')::boolean,false)
       AND NOT COALESCE((n->>'is_natural_person')::boolean,false)
  ) s;

  IF COALESCE((v_net->>'cycle_detected')::boolean,false) THEN
    v_unres := v_unres || jsonb_build_array(jsonb_build_object('reason','CYCLE','detail', v_net->'cycles'));
  END IF;
  IF (v_net->'truncation_reasons') @> '["DEPTH_LIMIT"]'::jsonb THEN
    v_unres := v_unres || jsonb_build_array(jsonb_build_object('reason','DEPTH_LIMIT','detail', v_net->'frontier'));
  END IF;
  IF (v_net->'truncation_reasons') @> '["NODE_LIMIT"]'::jsonb THEN
    v_unres := v_unres || jsonb_build_array(jsonb_build_object('reason','NODE_LIMIT',
      'detail', jsonb_build_object('discovered', v_net->'discovered_node_count',
                                   'returned', v_net->'node_count')));
  END IF;
  IF (v_net->'truncation_reasons') @> '["REGULATOR_SCOPE_RESTRICTED"]'::jsonb THEN
    v_unres := v_unres || jsonb_build_array(jsonb_build_object('reason','REGULATOR_SCOPE_RESTRICTED',
      'detail', jsonb_build_object('restricted_node_count', v_net->'restricted_node_count')));
  END IF;

  RETURN jsonb_build_object('status','RESOLVED','entity_id',_entity_id,'regulator_id',v_reg,
    'as_of', COALESCE(_as_of, CURRENT_DATE), 'policy', v_p,
    'ubos', v_ubos, 'unresolved', v_unres,
    'truncated', v_net->'truncated', 'cycle_detected', v_net->'cycle_detected',
    'network_node_count', v_net->'node_count');
END $function$;
CREATE OR REPLACE FUNCTION public.entity_ownership_network(_entity_id uuid, _as_of date DEFAULT CURRENT_DATE, _max_depth integer DEFAULT 10, _max_nodes integer DEFAULT 300)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE uid uuid := auth.uid(); v_reg uuid;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE='42501'; END IF;
  IF _entity_id IS NULL THEN RAISE EXCEPTION 'ENTITY_REQUIRED' USING ERRCODE='22023'; END IF;
  IF _max_depth IS NULL OR _max_depth < 1 OR _max_depth > 25 THEN
    RAISE EXCEPTION 'INVALID_DEPTH_LIMIT' USING ERRCODE='22023';
  END IF;
  IF _max_nodes IS NULL OR _max_nodes < 1 OR _max_nodes > 1000 THEN
    RAISE EXCEPTION 'INVALID_NODE_LIMIT' USING ERRCODE='22023';
  END IF;

  -- internal only: entity memberships never reach the network
  IF NOT (public.is_super_admin(uid) OR (public.sec_is_internal_user(uid) AND public.has_permission(uid,'entity_structure','view'))) THEN
    RAISE EXCEPTION 'PERMISSION_DENIED' USING ERRCODE='42501';
  END IF;
  v_reg := public.entity_reporting_regulator(_entity_id);
  IF NOT public.regulatory_scope_allows(uid,'entity_structure','view', v_reg, NULL, NULL, _entity_id, NULL) THEN
    RAISE EXCEPTION 'REGULATOR_SCOPE_DENIED' USING ERRCODE='42501';
  END IF;

  RETURN public.entity_ownership_network_core(_entity_id, COALESCE(_as_of, CURRENT_DATE), _max_depth, _max_nodes, uid);
END $function$;
