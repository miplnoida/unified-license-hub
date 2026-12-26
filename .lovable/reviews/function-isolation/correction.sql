-- Context-free regulator membership is identity information, not module authority.
-- Keep its historical semantics for AML/CFT and account-target enumeration.
COMMENT ON FUNCTION public.sec_user_regulators(uuid) IS 'Identity/legacy regulator union only. Module authority must use the function-aware overload; AML/CFT retains historical semantics.';
CREATE OR REPLACE FUNCTION public.sec_user_regulators(_user_id uuid,_modules text[])
RETURNS uuid[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 WITH mods AS (
   SELECT DISTINCT m,public.staff_module_function(m) AS fn FROM unnest(COALESCE(_modules,'{}'::text[])) m
   WHERE NOT public.staff_module_ended(_user_id,m)
 ), regs AS (
   SELECT p.regulator_id AS r FROM public.profiles p WHERE p.id=_user_id AND p.regulator_id IS NOT NULL AND EXISTS(SELECT 1 FROM mods)
   UNION
   SELECT sp.regulator_id FROM public.staff_portfolios sp
   WHERE sp.user_id=_user_id AND sp.regulator_id IS NOT NULL AND sp.status='active'
     AND sp.effective_from<=now() AND (sp.effective_to IS NULL OR sp.effective_to>now())
     AND public.staff_portfolio_attaches(sp.id,sp.coverage_mode,sp.regulatory_function_id)
     AND EXISTS(SELECT 1 FROM mods m WHERE sp.regulatory_function_id IS NULL OR sp.regulatory_function_id=m.fn)
   UNION
   SELECT v.value_id FROM public.sec_user_roles ur
   JOIN public.sec_roles ro ON ro.id=ur.role_id AND COALESCE(ro.status,'active')='active'
   JOIN public.sec_role_scopes rs ON rs.role_id=ro.id
   JOIN public.sec_modules sm ON sm.id=rs.module_id
   JOIN public.sec_scope_types st ON st.id=rs.scope_type_id AND st.key='regulator'
   JOIN public.sec_role_scope_values v ON v.role_scope_id=rs.id AND v.value_id IS NOT NULL
   WHERE ur.user_id=_user_id AND COALESCE(ur.status,'active')='active'
     AND (ur.effective_from IS NULL OR ur.effective_from<=now())
     AND (ur.effective_until IS NULL OR ur.effective_until>=now())
     AND EXISTS(SELECT 1 FROM mods m WHERE sm.key=m.m OR (sm.key='supervisory_spine' AND m.m IN ('supervisory_spine','prudential_supervision','inspection_management','market_conduct')))
 ) SELECT COALESCE(array_agg(DISTINCT r) FILTER(WHERE r IS NOT NULL),'{}'::uuid[]) FROM regs;
$$;
REVOKE ALL ON FUNCTION public.sec_user_regulators(uuid,text[]) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.sec_user_regulators(uuid,text[]) TO service_role;
CREATE OR REPLACE FUNCTION public.sec_actor_covers_regulators(_actor uuid,_regulators uuid[],_modules text[])
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT _actor IS NOT NULL AND (public.is_super_admin(_actor) OR (
 cardinality(COALESCE(_regulators,'{}'::uuid[]))>0 AND NOT EXISTS(SELECT 1 FROM unnest(_regulators) r WHERE r IS NULL)
 AND _regulators <@ public.sec_user_regulators(_actor,_modules)));
$$;
REVOKE ALL ON FUNCTION public.sec_actor_covers_regulators(uuid,uuid[],text[]) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.sec_actor_covers_regulators(uuid,uuid[],text[]) TO service_role;
CREATE OR REPLACE FUNCTION public.sec_actor_covers_entity(_actor uuid,_entity_id uuid,_modules text[])
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT _actor IS NOT NULL AND _entity_id IS NOT NULL AND EXISTS(SELECT 1 FROM public.licensees l WHERE l.id=_entity_id AND (
 public.is_super_admin(_actor) OR (public.sec_actor_covers_regulators(_actor,public.sec_entity_regulators(_entity_id),_modules)
 AND EXISTS(SELECT 1 FROM unnest(_modules) m WHERE NOT public.staff_module_ended(_actor,m)
 AND public.staff_portfolio_allows(_actor,NULL::uuid,public.staff_module_function(m),l.sector_id,l.sub_sector_id,l.id)))));
$$;
REVOKE ALL ON FUNCTION public.sec_actor_covers_entity(uuid,uuid,text[]) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.sec_actor_covers_entity(uuid,uuid,text[]) TO service_role;
CREATE OR REPLACE FUNCTION public.sec_actor_covers_regulators(_actor uuid,_regulators uuid[])
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT public.sec_actor_covers_regulators(_actor,_regulators,ARRAY['user_management','role_management']);
$$;
CREATE OR REPLACE FUNCTION public.sec_actor_covers_entity(_actor uuid,_entity_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT public.sec_actor_covers_entity(_actor,_entity_id,ARRAY['user_management','role_management']);
$$;


CREATE OR REPLACE FUNCTION public.address_projection_queue()
 RETURNS TABLE(source_kind text, source_id uuid, subject_label text, reason text, address_preview text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _all boolean; _regs uuid[];
BEGIN
  _uid := public.address_require('view');
  _all := public.is_super_admin(_uid);
  _regs := coalesce(public.sec_user_regulators(_uid, ARRAY['address_management']), ARRAY[]::uuid[]);

  RETURN QUERY
  -- fit & proper declarations whose person is not yet linked to a canonical party (B3 queue)
  SELECT 'FP_DECLARATION'::text, f.id, f.full_name::text,
         'UNRESOLVED_PERSON_IDENTITY'::text, left(f.address, 120)::text
    FROM public.fp_individuals f
   WHERE coalesce(btrim(f.address), '') <> ''
     AND NOT EXISTS (SELECT 1 FROM public.fp_individual_party_links l WHERE l.fp_individual_id = f.id)
     AND (_all OR f.regulator_id = ANY (_regs))
  UNION ALL
  -- registrations holding an address but not yet bound to an entity
  SELECT 'REGISTRATION'::text, r.id, coalesce(r.applicant_name, r.registration_reference)::text,
         'UNBOUND_REGISTRATION'::text, left(r.physical_address ->> 'street', 120)::text
    FROM public.registrations r
   WHERE jsonb_typeof(r.physical_address) = 'object'
     AND coalesce(btrim(r.physical_address ->> 'street'), '') <> ''
     AND NOT EXISTS (SELECT 1 FROM public.registration_entity_bindings b WHERE b.registration_id = r.id)
     AND (_all OR EXISTS (SELECT 1 FROM public.sectors s
                           WHERE s.id = r.sector_id AND s.regulator_id = ANY (_regs)))
  ORDER BY 1, 3;
END $function$;

CREATE OR REPLACE FUNCTION public.fee_assessment_ensure(_application_id uuid, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_app record;
  v_res jsonb;
  v_line jsonb;
  v_total numeric := 0;
  v_id uuid;
  v_seq bigint;
  v_no text;
  v_i int := 0;
BEGIN
  IF NOT public.fee_can_view_application_finance(v_uid, _application_id) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE = '42501',
      DETAIL = 'You do not have access to the financial record of this application.';
  END IF;
  -- Staff reach a fee record, new or existing, only for a regulator they are assigned to.
  IF public.is_internal_staff_user(v_uid) AND NOT public.is_super_admin(v_uid)
     AND NOT public.sec_actor_covers_regulators(v_uid, ARRAY[public.fee_event_regulator(_application_id)], ARRAY['fee_management']) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE = '42501',
      DETAIL = 'This record is not available to you, or belongs to a regulator outside your assignment.';
  END IF;

  SELECT id, applicant_id, entity_id, request_kind, data INTO v_app
    FROM public.applications WHERE id = _application_id FOR UPDATE;
  IF v_app.id IS NULL THEN
    RAISE EXCEPTION 'APPLICATION_NOT_FOUND' USING ERRCODE = 'P0002';
  END IF;

  SELECT id INTO v_id FROM public.fee_assessments
   WHERE application_id = _application_id AND status <> 'VOID' LIMIT 1;
  IF v_id IS NOT NULL THEN
    RETURN public.fee_assessment_state(_application_id);
  END IF;

  -- Recording a new fee is a fee-officer action for staff: fee rights over the application's
  -- regulator are required. Applicants and institution users are unaffected.
  IF public.is_internal_staff_user(v_uid)
     AND NOT public.fee_can_administer_regulator(v_uid, public.fee_event_regulator(_application_id)) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE = '42501',
      DETAIL = 'Recording a fee needs fee rights for the regulator of this application.';
  END IF;

  v_res := public.fee_assessment_resolve_lines(_application_id);

  SELECT COALESCE(sum((x->>'amount')::numeric), 0) INTO v_total
    FROM jsonb_array_elements(COALESCE(v_res->'lines','[]'::jsonb)) x
   WHERE COALESCE((x->>'blocking')::boolean, true);

  v_seq := nextval('public.fee_assessment_number_seq');
  v_no := 'FA-' || to_char(now(), 'YYYY') || '-' || lpad(v_seq::text, 6, '0');

  INSERT INTO public.fee_assessments(
    assessment_number, subject_type, application_id, license_id, service_id, entity_id,
    request_kind, matter_kind, service_code, basis, resolution_source, config_snapshot,
    lines, assessed_total, currency, status, assessed_by, assessed_source, idempotency_key)
  VALUES (
    v_no, 'APPLICATION', _application_id,
    NULLIF(btrim(COALESCE(v_res->>'license_id','')),'')::uuid,
    NULLIF(btrim(COALESCE(v_res->>'service_id','')),'')::uuid,
    v_app.entity_id, v_app.request_kind, v_res->>'matter_kind', v_res->>'service_code',
    COALESCE(v_res->>'basis','NO_FEE_RESOLVED'), COALESCE(v_res->>'source','NONE'),
    COALESCE(v_res->'config_snapshot','{}'::jsonb),
    COALESCE(v_res->'lines','[]'::jsonb), ROUND(v_total,2),
    COALESCE(v_res->>'currency',public.monetary_base_currency()), 'ASSESSED', v_uid, 'SERVER',
    'APP:' || _application_id::text || ':' || v_seq::text)
  ON CONFLICT DO NOTHING
  RETURNING id INTO v_id;

  IF v_id IS NULL THEN
    -- lost a concurrent race: the winner's assessment is authoritative
    RETURN public.fee_assessment_state(_application_id);
  END IF;

  FOR v_line IN SELECT value FROM jsonb_array_elements(COALESCE(v_res->'lines','[]'::jsonb)) LOOP
    v_i := v_i + 1;
    INSERT INTO public.fee_assessment_lines(
      assessment_id, line_no, fee_type_code, fee_type_id, description, unit_amount, quantity,
      amount, currency, fee_configuration_id, binding_id, blocking, source_snapshot)
    VALUES (v_id, v_i, v_line->>'fee_type_code',
      NULLIF(btrim(COALESCE(v_line->>'fee_type_id','')),'')::uuid,
      v_line->>'description',
      ROUND(COALESCE((v_line->>'unit_amount')::numeric, (v_line->>'amount')::numeric, 0),2),
      COALESCE((v_line->>'quantity')::numeric, 1),
      ROUND(COALESCE((v_line->>'amount')::numeric,0),2),
      COALESCE(v_line->>'currency', v_res->>'currency', public.monetary_base_currency()),
      NULLIF(btrim(COALESCE(v_line->>'fee_configuration_id','')),'')::uuid,
      NULLIF(btrim(COALESCE(v_line->>'binding_id','')),'')::uuid,
      COALESCE((v_line->>'blocking')::boolean, true), v_line);
  END LOOP;

  IF v_total > 0 THEN
    INSERT INTO public.fee_ledger_entries(assessment_id, application_id, entry_type, amount,
                                          currency, reason, metadata, created_by)
    VALUES (v_id, _application_id, 'CHARGE', ROUND(v_total,2),
            COALESCE(v_res->>'currency',public.monetary_base_currency()),
            COALESCE(_reason, 'Assessment of record raised'),
            jsonb_build_object('assessment_number', v_no, 'source', v_res->>'source'), v_uid);
  END IF;

  INSERT INTO public.audit_logs(user_id, action, entity_type, entity_id, new_value, metadata)
  VALUES (v_uid, 'fee.assessment.created', 'fee_assessment', v_id,
          jsonb_build_object('application_id', _application_id, 'assessed_total', ROUND(v_total,2),
                             'currency', COALESCE(v_res->>'currency',public.monetary_base_currency())),
          jsonb_build_object('assessment_number', v_no, 'source', v_res->>'source',
                             'basis', v_res->>'basis'));

  RETURN public.fee_assessment_state(_application_id);
END $function$;

CREATE OR REPLACE FUNCTION public.assign_primary_user(_entity_id uuid, _user_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_res jsonb;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('error','Not authenticated','code','UNAUTHORIZED','http',401);
  END IF;
  -- Dedicated permission (owner decision): Super Administrator, or internal staff holding
  -- "Assign Primary User". Built-in administrator level alone is no longer enough.
  IF NOT COALESCE(public.is_super_admin(v_uid)
       OR (public.is_internal_staff(v_uid)
           AND public.has_permission(v_uid, 'license_management', 'assign_primary_user')), false) THEN
    RETURN jsonb_build_object('error','You do not have permission to assign a Primary User','code','FORBIDDEN','http',403);
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.licensees WHERE id = _entity_id) THEN
    RETURN jsonb_build_object('error','Entity not found','code','ENTITY_NOT_FOUND','http',404);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = _user_id) THEN
    RETURN jsonb_build_object('error','User not found','code','USER_NOT_FOUND','http',404);
  END IF;

  -- Strict scope: every regulator of the institution must be inside the officer's own regulators;
  -- an institution with no resolvable regulator is Super-Administrator-only.
  IF NOT COALESCE(public.sec_actor_covers_entity(v_uid, _entity_id, ARRAY['license_management']), false) THEN
    RETURN jsonb_build_object('error','This institution is outside your regulator scope','code','ENTITY_OUT_OF_SCOPE','http',403);
  END IF;
  -- Nobody assigns themselves, or acts on an institution they belong to.
  IF v_uid = _user_id
     OR EXISTS (SELECT 1 FROM public.entity_user_memberships m WHERE m.user_id = v_uid AND m.entity_id = _entity_id AND m.status = 'APPROVED')
     OR EXISTS (SELECT 1 FROM public.entity_user_access a WHERE a.user_id = v_uid AND a.entity_id = _entity_id AND a.is_active)
     OR EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = v_uid AND p.licensee_id = _entity_id) THEN
    RETURN jsonb_build_object('error','You cannot assign a Primary User for an institution you belong to','code','CONFLICT_OF_INTEREST','http',403);
  END IF;
  IF public.is_internal_staff(_user_id)
     OR EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _user_id
              AND (p.user_type = 'employee'
                   OR (p.licensee_id IS NOT NULL AND p.licensee_id <> _entity_id)))
     OR EXISTS (SELECT 1 FROM public.user_roles ur WHERE ur.user_id = _user_id
                 AND ur.role::text NOT IN ('applicant','pre_licensee','licensee_primary','licensee_secondary'))
     OR EXISTS (SELECT 1 FROM public.sec_user_roles ur WHERE ur.user_id = _user_id AND ur.status = 'active'
                 AND public.sec_role_is_protected(ur.role_id)) THEN
    RETURN jsonb_build_object('error','This account cannot be made a Primary User of this institution','code','TARGET_NOT_ELIGIBLE','http',409);
  END IF;
  IF EXISTS (SELECT 1 FROM public.entity_user_access
              WHERE entity_id = _entity_id AND access_type = 'primary_user' AND is_active AND user_id = _user_id) THEN
    RETURN jsonb_build_object('error','This user is already the active Primary User for this entity.',
      'code','ALREADY_PRIMARY','http',409);
  END IF;

  BEGIN
    v_res := public.entity_primary_user_replace_internal(_entity_id, _user_id, v_uid, 'direct');
  EXCEPTION WHEN SQLSTATE 'PU516' THEN
    RETURN jsonb_build_object('error','Changing an existing Primary User is temporarily suspended. No change was made.',
      'code','S16_NOT_READY','http',409);
  END;

  RETURN jsonb_build_object('success', true, 'http', 200,
    'entity_id', _entity_id, 'user_id', _user_id,
    'previous_user_id', v_res->'previous_user_ids'->>0,
    'previous_outcomes', v_res->'previous_outcomes');
END;
$function$;

CREATE OR REPLACE FUNCTION public.complaint_duplicate_decision_allowed(_actor uuid, _pair_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _actor IS NOT NULL
     AND _pair_id IS NOT NULL
     AND public.has_complaint_perm(_actor, 'triage')
     AND EXISTS (SELECT 1 FROM public.complaint_duplicate_pairs dp WHERE dp.id = _pair_id)
     AND NOT EXISTS (
       SELECT 1
         FROM public.complaint_duplicate_pairs dp
         JOIN public.complaints c ON c.id IN (dp.primary_complaint_id, dp.candidate_complaint_id)
        WHERE dp.id = _pair_id
          AND NOT (
            public.is_super_admin(_actor)
            OR CASE
                 WHEN COALESCE(c.license_holder_id, c.licensee_id) IS NOT NULL
                   THEN public.sec_actor_covers_entity(_actor, COALESCE(c.license_holder_id, c.licensee_id), ARRAY['complaint_management'])
                 WHEN c.regulator_id IS NOT NULL
                   THEN c.regulator_id = ANY (public.sec_user_regulators(_actor, ARRAY['complaint_management']))
                 ELSE true
               END));
$function$;

CREATE OR REPLACE FUNCTION public.enforcement_publication_action(_case_id uuid, _action text, _payload jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_case enforcement_actions;
  v_act text := upper(coalesce(_action, ''));
  v_summary text := nullif(btrim(_payload->>'public_summary'), '');
  v_note text := nullif(btrim(_payload->>'note'), '');
  v_new text;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_case FROM enforcement_actions WHERE id = _case_id FOR UPDATE;
  IF v_case.id IS NULL THEN
    RAISE EXCEPTION 'Enforcement case not found' USING ERRCODE = 'P0002';
  END IF;
  IF NOT public.can_read_enforcement(v_uid, v_case.entity_id) THEN
    RAISE EXCEPTION 'You are not authorised for this enforcement case' USING ERRCODE = '42501';
  END IF;
  -- Regulator scope: a cross-entity view right never reaches another regulator's case.
  IF NOT public.sec_actor_covers_entity(v_uid, v_case.entity_id, ARRAY['enforcement_management']) THEN
    RAISE EXCEPTION 'This enforcement case belongs to a regulator outside your scope' USING ERRCODE = '42501';
  END IF;

  IF v_act = 'REQUEST' THEN
    IF NOT public.has_permission(v_uid, 'enforcement_management', 'workflow_action') THEN
      RAISE EXCEPTION 'You do not hold the authority required to request publication' USING ERRCODE = '42501';
    END IF;
    IF v_case.decision_at IS NULL OR v_case.withdrawn_at IS NOT NULL THEN
      RAISE EXCEPTION 'Only a decided enforcement case can be put forward for publication' USING ERRCODE = '22023';
    END IF;
    IF v_case.publication_state IN ('requested','published') THEN
      RAISE EXCEPTION 'Publication is already % for this case', v_case.publication_state USING ERRCODE = '22023';
    END IF;
    IF v_summary IS NULL OR length(v_summary) < 20 THEN
      RAISE EXCEPTION 'A public summary of at least 20 characters is required' USING ERRCODE = '22023';
    END IF;
    v_new := 'requested';
    PERFORM set_config('app.enforcement_publication', 'on', true);
    UPDATE enforcement_actions SET publication_state = v_new, public_summary = v_summary,
      publication_requested_by = v_uid, publication_requested_at = now(),
      publication_decided_by = NULL, publication_decided_at = NULL, publication_decision_note = NULL,
      updated_at = now()
     WHERE id = _case_id;

  ELSIF v_act IN ('AUTHORISE','REFUSE') THEN
    IF NOT public.has_permission(v_uid, 'enforcement_management', 'publish') THEN
      RAISE EXCEPTION 'You do not hold the publication authority required to authorise publication' USING ERRCODE = '42501';
    END IF;
    IF v_case.publication_state <> 'requested' THEN
      RAISE EXCEPTION 'There is no publication request awaiting authorisation on this case' USING ERRCODE = '22023';
    END IF;
    -- Independent authorisation, no Super Administrator exemption.
    IF v_uid IN (coalesce(v_case.publication_requested_by, '00000000-0000-0000-0000-000000000000'::uuid),
                 coalesce(v_case.referred_by, '00000000-0000-0000-0000-000000000000'::uuid),
                 coalesce(v_case.opened_by, '00000000-0000-0000-0000-000000000000'::uuid),
                 coalesce(v_case.decision_authority, '00000000-0000-0000-0000-000000000000'::uuid)) THEN
      RAISE EXCEPTION 'Independent authorisation: the officer who requested publication, referred the case or took the decision cannot authorise its publication'
        USING ERRCODE = '42501';
    END IF;
    IF v_act = 'REFUSE' AND (v_note IS NULL OR length(v_note) < 10) THEN
      RAISE EXCEPTION 'A reason of at least 10 characters is required to refuse publication' USING ERRCODE = '22023';
    END IF;
    v_new := CASE WHEN v_act = 'AUTHORISE' THEN 'published' ELSE 'refused' END;
    PERFORM set_config('app.enforcement_publication', 'on', true);
    UPDATE enforcement_actions SET publication_state = v_new,
      publication_decided_by = v_uid, publication_decided_at = now(), publication_decision_note = v_note,
      updated_at = now()
     WHERE id = _case_id;

  ELSIF v_act = 'WITHDRAW' THEN
    IF NOT public.has_permission(v_uid, 'enforcement_management', 'publish') THEN
      RAISE EXCEPTION 'You do not hold the publication authority required to withdraw publication' USING ERRCODE = '42501';
    END IF;
    IF v_case.publication_state <> 'published' THEN
      RAISE EXCEPTION 'This case is not published' USING ERRCODE = '22023';
    END IF;
    IF v_note IS NULL OR length(v_note) < 10 THEN
      RAISE EXCEPTION 'A reason of at least 10 characters is required to withdraw publication' USING ERRCODE = '22023';
    END IF;
    v_new := 'withdrawn';
    PERFORM set_config('app.enforcement_publication', 'on', true);
    UPDATE enforcement_actions SET publication_state = v_new,
      publication_decided_by = v_uid, publication_decided_at = now(), publication_decision_note = v_note,
      updated_at = now()
     WHERE id = _case_id;
  ELSE
    RAISE EXCEPTION 'Unknown publication action %', _action USING ERRCODE = '22023';
  END IF;
  PERFORM set_config('app.enforcement_publication', 'off', true);

  INSERT INTO enforcement_case_events (case_id, event_type, actor_id, note, detail)
  VALUES (_case_id, 'PUBLICATION_' || v_act, v_uid, coalesce(v_note, v_summary),
          jsonb_build_object('from_state', v_case.publication_state, 'to_state', v_new));

  PERFORM public.log_compliance_audit_as_actor(
    v_uid, 'WORKFLOW_TRANSITION'::compliance_audit_action, 'enforcement_actions', _case_id::text,
    jsonb_build_object('publication_state', v_case.publication_state),
    jsonb_build_object('publication_state', v_new),
    coalesce(v_note, v_summary), NULL, NULL, NULL,
    jsonb_build_object('process', 'P11', 'action', 'PUBLICATION_' || v_act));

  RETURN jsonb_build_object('case_id', _case_id, 'publication_state', v_new);
END $function$;

CREATE OR REPLACE FUNCTION public.entity_access_request_authority(_actor uuid, _id uuid, _stage text)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE r public.entity_user_access_requests%ROWTYPE; v_found boolean; v_primary boolean; v_subject uuid; v_target_user uuid;
BEGIN
  IF _actor IS NULL THEN RAISE EXCEPTION 'Authentication required' USING ERRCODE='42501'; END IF;
  IF _stage IS NULL OR _stage NOT IN ('review','decide') THEN RAISE EXCEPTION 'Unknown stage' USING ERRCODE='22023'; END IF;
  SELECT * INTO r FROM public.entity_user_access_requests WHERE id = _id;
  IF r.id IS NULL THEN RAISE EXCEPTION 'Request not found' USING ERRCODE='22023'; END IF;

  -- 1. Permission for this stage.
  IF NOT COALESCE(public.is_super_admin(_actor)
       OR (public.is_internal_staff(_actor)
           AND public.has_permission(_actor, 'license_management', CASE _stage WHEN 'review' THEN 'workflow_action' ELSE 'approve' END)), false) THEN
    RAISE EXCEPTION 'You do not have permission to % portal access requests', _stage USING ERRCODE='42501';
  END IF;

  -- 2. The institution must exist.
  SELECT true INTO v_found FROM public.licensees l WHERE l.id = r.entity_id;
  IF r.entity_id IS NULL OR v_found IS NOT TRUE THEN
    RAISE EXCEPTION 'The request has no valid institution' USING ERRCODE='42501';
  END IF;

  -- 3. Regulator scope (strict: an institution with no resolvable regulator is Super-Administrator-only).
  IF NOT COALESCE(public.sec_actor_covers_entity(_actor, r.entity_id, ARRAY['license_management']), false) THEN
    RAISE EXCEPTION 'This institution is outside your regulator scope' USING ERRCODE='42501';
  END IF;

  -- 4. Institution-level restriction: nobody acts on an institution they belong to.
  IF EXISTS (SELECT 1 FROM public.entity_user_memberships m WHERE m.user_id = _actor AND m.entity_id = r.entity_id AND m.status = 'APPROVED')
     OR EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _actor AND p.licensee_id = r.entity_id) THEN
    RAISE EXCEPTION 'You cannot act on a request for an institution you belong to' USING ERRCODE='42501';
  END IF;

  -- 5. Requester, reviewer and decider are three different people.
  IF r.submitted_by IS NULL OR r.submitted_by = _actor THEN
    RAISE EXCEPTION 'The requester cannot review or decide' USING ERRCODE='42501';
  END IF;
  IF _stage = 'decide' THEN
    IF r.reviewed_by IS NULL THEN RAISE EXCEPTION 'Request must be reviewed before a decision' USING ERRCODE='42501'; END IF;
    IF r.reviewed_by = _actor THEN RAISE EXCEPTION 'The reviewing officer cannot also decide (maker-checker)' USING ERRCODE='42501'; END IF;
    IF r.reviewed_by = r.submitted_by THEN RAISE EXCEPTION 'The requester cannot also be the reviewer' USING ERRCODE='42501'; END IF;
  END IF;

  -- 6. Any target membership must belong to the request's institution.
  IF r.request_type IN ('CHANGE_ROLE','REMOVE_USER') AND r.target_membership_id IS NULL THEN
    RAISE EXCEPTION 'The request has no target user' USING ERRCODE='42501';
  END IF;
  IF r.target_membership_id IS NOT NULL THEN
    SELECT m.user_id INTO v_target_user FROM public.entity_user_memberships m
     WHERE m.id = r.target_membership_id AND m.entity_id = r.entity_id;
    IF v_target_user IS NULL THEN
      RAISE EXCEPTION 'The target user does not belong to this institution' USING ERRCODE='42501';
    END IF;
  END IF;

  -- 7. The requested role must be a valid, active role of the right kind.
  IF r.request_type IN ('ADD_USER','CHANGE_ROLE','PRIMARY_USER_CHANGE') THEN
    SELECT mr.is_primary_representative INTO v_primary FROM public.entity_membership_roles mr
     WHERE mr.id = r.requested_role_id AND mr.is_active;
    IF v_primary IS NULL THEN RAISE EXCEPTION 'The requested role is not valid' USING ERRCODE='42501'; END IF;
    IF v_primary IS DISTINCT FROM (r.request_type = 'PRIMARY_USER_CHANGE') THEN
      RAISE EXCEPTION 'The requested role does not match the request type' USING ERRCODE='42501';
    END IF;
  ELSIF r.request_type <> 'REMOVE_USER' THEN
    RAISE EXCEPTION 'Unknown request type' USING ERRCODE='42501';
  END IF;

  -- 8. Staff and protected accounts are never given institution membership.
  IF r.request_type IN ('ADD_USER','PRIMARY_USER_CHANGE') THEN
    IF COALESCE(btrim(r.subject_email), '') = '' THEN RAISE EXCEPTION 'The request has no subject email' USING ERRCODE='42501'; END IF;
    SELECT p.id INTO v_subject FROM public.profiles p WHERE lower(p.email) = lower(r.subject_email) LIMIT 1;
    IF v_subject IS NOT NULL AND public.is_internal_staff(v_subject) THEN
      RAISE EXCEPTION 'A staff account cannot be made an institution user' USING ERRCODE='42501';
    END IF;
  END IF;
  IF r.request_type = 'CHANGE_ROLE' AND v_target_user IS NOT NULL AND public.is_internal_staff(v_target_user) THEN
    RAISE EXCEPTION 'A staff account cannot be made an institution user' USING ERRCODE='42501';
  END IF;
END $function$;

CREATE OR REPLACE FUNCTION public.entity_primary_user_status(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_actor uuid := auth.uid();
BEGIN
  -- Unknown and out-of-scope institutions are refused identically.
  IF v_actor IS NULL
     OR _entity_id IS NULL
     OR NOT (public.is_super_admin(v_actor)
             OR (public.is_internal_staff(v_actor)
                 AND public.sec_actor_covers_entity(v_actor, _entity_id, ARRAY['license_management'])))
     OR NOT EXISTS (SELECT 1 FROM public.licensees l WHERE l.id = _entity_id) THEN
    RAISE EXCEPTION 'ENTITY_NOT_AVAILABLE: this institution is not available to you'
      USING ERRCODE = '42501';
  END IF;
  RETURN public.entity_primary_user_status_internal(_entity_id);
END;
$function$;

CREATE OR REPLACE FUNCTION public.fee_assessment_overview(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_state jsonb;
  v_internal boolean;
  v_aid uuid;
BEGIN
  v_internal := public.is_internal_staff_user(v_uid);
  -- Staff read a financial record only for a regulator they are assigned to.
  IF v_internal AND NOT public.is_super_admin(v_uid)
     AND NOT public.sec_actor_covers_regulators(v_uid, ARRAY[public.fee_event_regulator(_application_id)], ARRAY['fee_management']) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE = '42501',
      DETAIL = 'This record is not available to you, or belongs to a regulator outside your assignment.';
  END IF;
  v_state := public.fee_assessment_state(_application_id);
  v_aid := NULLIF(v_state->>'assessment_id','')::uuid;

  RETURN v_state || jsonb_build_object(
    'is_internal', v_internal,
    'payments', COALESCE((SELECT jsonb_agg(jsonb_build_object(
        'id', p.id, 'amount', p.amount, 'currency', p.currency, 'status', p.status,
        'payment_method', p.payment_method, 'payment_channel', p.payment_channel,
        'offline_method', p.offline_method, 'verification_status', p.verification_status,
        'transaction_ref', p.transaction_ref, 'receipt_number', p.receipt_number,
        'paid_at', p.paid_at, 'created_at', p.created_at) ORDER BY p.created_at DESC)
      FROM public.payments p WHERE p.application_id = _application_id), '[]'::jsonb),
    'allocations', COALESCE((SELECT jsonb_agg(to_jsonb(al) ORDER BY al.allocated_at DESC)
      FROM public.fee_payment_allocations al WHERE al.assessment_id = v_aid), '[]'::jsonb),
    'waivers', COALESCE((SELECT jsonb_agg(to_jsonb(w) ORDER BY w.requested_at DESC)
      FROM public.fee_waivers w WHERE w.assessment_id = v_aid), '[]'::jsonb),
    'refunds', COALESCE((SELECT jsonb_agg(to_jsonb(r) ORDER BY r.created_at DESC)
      FROM public.refunds r JOIN public.payments p ON p.id = r.payment_id
     WHERE p.application_id = _application_id), '[]'::jsonb),
    'ledger', COALESCE((SELECT jsonb_agg(to_jsonb(l) ORDER BY l.created_at, l.id)
      FROM public.fee_ledger_entries l
     WHERE l.application_id = _application_id OR l.assessment_id = v_aid), '[]'::jsonb),
    'reconciliation_exceptions', CASE WHEN v_internal THEN
        COALESCE((SELECT jsonb_agg(to_jsonb(ri) ORDER BY ri.created_at DESC)
          FROM public.fee_reconciliation_items ri
         WHERE ri.status IN ('UNMATCHED','EXCEPTION')
           AND public.fee_reconciliation_in_scope(v_uid, ri.payment_id, ri.run_id)
           AND (ri.assessment_id = v_aid
                OR ri.payment_id IN (SELECT id FROM public.payments WHERE application_id = _application_id))), '[]'::jsonb)
      ELSE '[]'::jsonb END,
    -- Audit trail of the whole financial record: payments, the assessment, and the waivers,
    -- refunds and statement lines that belong to them.
    'audit', CASE WHEN v_internal THEN
        COALESCE((SELECT jsonb_agg(jsonb_build_object('action', al.action, 'at', al.created_at,
                                                      'user_id', al.user_id, 'metadata', al.metadata)
                                   ORDER BY al.created_at DESC)
          FROM public.audit_logs al
         WHERE al.entity_id::text IN (
                 SELECT p.id::text FROM public.payments p WHERE p.application_id = _application_id
                 UNION ALL SELECT v_aid::text WHERE v_aid IS NOT NULL
                 UNION ALL SELECT w.id::text FROM public.fee_waivers w WHERE w.assessment_id = v_aid
                 UNION ALL SELECT r.id::text FROM public.refunds r JOIN public.payments p ON p.id = r.payment_id
                            WHERE p.application_id = _application_id
                 UNION ALL SELECT ri.id::text FROM public.fee_reconciliation_items ri
                            WHERE ri.payment_id IN (SELECT id FROM public.payments WHERE application_id = _application_id))), '[]'::jsonb)
      ELSE '[]'::jsonb END);
END $function$;

CREATE OR REPLACE FUNCTION public.fee_can_administer_regulator(_uid uuid, _regulator_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _uid IS NOT NULL AND (public.is_super_admin(_uid)
     OR (public.has_permission(_uid,'fee_management','edit')
         AND _regulator_id IS NOT NULL
         AND public.sec_actor_covers_regulators(_uid, ARRAY[_regulator_id], ARRAY['fee_management'])));
$function$;

CREATE OR REPLACE FUNCTION public.fee_collected_in_reporting_currency(_regulator_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  c public.monetary_configs;
  v_total numeric := 0; v_unconv int := 0; v_rows int := 0;
  v_unconv_by jsonb := '[]'::jsonb;
BEGIN
  IF NOT public.fee_can_administer(auth.uid()) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE = '42501';
  END IF;
  IF NOT public.is_super_admin(auth.uid())
     AND (_regulator_id IS NULL OR NOT public.sec_actor_covers_regulators(auth.uid(), ARRAY[_regulator_id], ARRAY['fee_management'])) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE = '42501',
      DETAIL = 'Choose one of your own regulators.';
  END IF;
  c := public.monetary_config_resolve(_regulator_id);

  SELECT COALESCE(sum(
           CASE WHEN al.reporting_currency = c.reporting_currency THEN al.reporting_amount
                WHEN upper(al.currency) = c.reporting_currency THEN al.amount
                WHEN al.base_currency = c.reporting_currency THEN al.base_amount END),0),
         count(*) FILTER (WHERE al.reporting_currency IS DISTINCT FROM c.reporting_currency
                            AND upper(al.currency) <> c.reporting_currency
                            AND al.base_currency IS DISTINCT FROM c.reporting_currency),
         count(*)
    INTO v_total, v_unconv, v_rows
    FROM public.fee_payment_allocations al
   WHERE al.reversed_at IS NULL
     AND (_regulator_id IS NULL OR al.regulator_id IS NOT DISTINCT FROM _regulator_id);

  SELECT COALESCE(jsonb_agg(jsonb_build_object('currency', x.currency, 'amount', x.amount, 'allocations', x.n)), '[]'::jsonb)
    INTO v_unconv_by
    FROM (
      SELECT upper(al.currency) AS currency, ROUND(sum(al.amount),2) AS amount, count(*) AS n
        FROM public.fee_payment_allocations al
       WHERE al.reversed_at IS NULL
         AND (_regulator_id IS NULL OR al.regulator_id IS NOT DISTINCT FROM _regulator_id)
         AND al.reporting_currency IS DISTINCT FROM c.reporting_currency
         AND upper(al.currency) <> c.reporting_currency
         AND al.base_currency IS DISTINCT FROM c.reporting_currency
       GROUP BY 1) x;

  RETURN jsonb_build_object(
    'reporting_currency', c.reporting_currency,
    'base_currency', c.base_currency,
    'booked_total', ROUND(v_total,2),
    'allocations', v_rows,
    'unconverted_allocations', v_unconv,
    'unconverted_by_currency', v_unconv_by,
    'completeness', CASE WHEN v_unconv = 0 THEN 'COMPLETE' ELSE 'INCOMPLETE' END,
    'basis', 'BOOKED_FX_PROVENANCE');
END
$function$;

CREATE OR REPLACE FUNCTION public.fee_reconciliation_in_scope(_uid uuid, _payment_id uuid, _run_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _uid IS NOT NULL AND (public.is_super_admin(_uid) OR (
    (public.has_permission(_uid,'fee_management','view') OR public.has_permission(_uid,'fee_management','edit'))
    AND CASE WHEN _payment_id IS NOT NULL
          THEN public.sec_actor_covers_regulators(_uid, ARRAY[public.fee_payment_regulator(_payment_id)], ARRAY['fee_management'])
          ELSE EXISTS (SELECT 1 FROM public.fee_reconciliation_runs r
                        WHERE r.id = _run_id
                          AND (r.run_by = _uid
                               OR (cardinality(public.sec_user_regulators(r.run_by, ARRAY['fee_management'])) > 0
                                   AND public.sec_user_regulators(r.run_by, ARRAY['fee_management']) <@ public.sec_user_regulators(_uid, ARRAY['fee_management']))))
        END));
$function$;

CREATE OR REPLACE FUNCTION public.fee_reconciliation_ingest(_source text, _statement_reference text, _items jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid(); v_run uuid; it jsonb; p record;
  v_sa boolean := public.is_super_admin(auth.uid());
  v_regs uuid[] := public.sec_user_regulators(auth.uid(), ARRAY['fee_management']);
  v_source text := upper(COALESCE(NULLIF(btrim(_source),''),'MANUAL'));
  v_stmt text := NULLIF(btrim(_statement_reference),'');
  v_matched int := 0; v_unmatched int := 0; v_exception int := 0;
  v_norm text; v_status text; v_code text; v_line int := 0; v_seen text[] := '{}';
  v_amt numeric; v_ccy text; v_date date;
BEGIN
  IF v_uid IS NULL OR NOT (v_sa OR (public.has_permission(v_uid,'fee_management','edit') AND cardinality(v_regs) > 0)) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF v_source NOT IN ('BANK_STATEMENT','PAYMENT_PROVIDER','MANUAL') THEN
    RAISE EXCEPTION 'INVALID_SOURCE' USING ERRCODE='22023';
  END IF;
  IF v_stmt IS NULL THEN
    RAISE EXCEPTION 'STATEMENT_REFERENCE_REQUIRED' USING ERRCODE='22023';
  END IF;
  IF _items IS NULL OR jsonb_typeof(_items) <> 'array' OR jsonb_array_length(_items) = 0 THEN
    RAISE EXCEPTION 'NO_ITEMS' USING ERRCODE='22023';
  END IF;
  IF jsonb_array_length(_items) > 500 THEN
    RAISE EXCEPTION 'TOO_MANY_ITEMS' USING ERRCODE='22023';
  END IF;
  IF EXISTS (SELECT 1 FROM public.fee_reconciliation_runs r
              WHERE upper(r.source) = v_source AND lower(btrim(r.statement_reference)) = lower(v_stmt)
                AND (v_sa OR r.run_by = v_uid OR public.sec_user_regulators(r.run_by, ARRAY['fee_management']) && v_regs)) THEN
    RAISE EXCEPTION 'STATEMENT_ALREADY_INGESTED' USING ERRCODE='22023';
  END IF;

  -- Every line is checked before anything is saved: a bad line saves nothing.
  FOR it IN SELECT value FROM jsonb_array_elements(_items) LOOP
    v_line := v_line + 1;
    IF jsonb_typeof(it) <> 'object'
       OR lower(regexp_replace(COALESCE(it->>'reference',''), '[^a-zA-Z0-9]', '', 'g')) = '' THEN
      RAISE EXCEPTION 'INVALID_ITEM_REFERENCE' USING ERRCODE='22023', DETAIL = 'line ' || v_line;
    END IF;
    IF COALESCE(it->>'amount','') !~ '^\s*[0-9]+(\.[0-9]+)?\s*$' OR (it->>'amount')::numeric <= 0 THEN
      RAISE EXCEPTION 'INVALID_ITEM_AMOUNT' USING ERRCODE='22023', DETAIL = 'line ' || v_line;
    END IF;
    IF NULLIF(btrim(COALESCE(it->>'currency','')),'') IS NULL THEN
      RAISE EXCEPTION 'CURRENCY_REQUIRED' USING ERRCODE='22023', DETAIL = 'line ' || v_line;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.currencies c WHERE upper(c.code) = upper(btrim(it->>'currency'))) THEN
      RAISE EXCEPTION 'INVALID_ITEM_CURRENCY' USING ERRCODE='22023', DETAIL = 'line ' || v_line;
    END IF;
    IF NULLIF(btrim(COALESCE(it->>'value_date','')),'') IS NOT NULL THEN
      IF btrim(it->>'value_date') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN
        RAISE EXCEPTION 'INVALID_ITEM_DATE' USING ERRCODE='22023', DETAIL = 'line ' || v_line;
      END IF;
      BEGIN
        v_date := btrim(it->>'value_date')::date;
      EXCEPTION WHEN OTHERS THEN
        RAISE EXCEPTION 'INVALID_ITEM_DATE' USING ERRCODE='22023', DETAIL = 'line ' || v_line;
      END;
      IF v_date > CURRENT_DATE THEN
        RAISE EXCEPTION 'INVALID_ITEM_DATE' USING ERRCODE='22023', DETAIL = 'line ' || v_line;
      END IF;
    END IF;
  END LOOP;

  INSERT INTO public.fee_reconciliation_runs(source, statement_reference, run_by)
  VALUES (v_source, v_stmt, v_uid)
  RETURNING id INTO v_run;

  FOR it IN SELECT value FROM jsonb_array_elements(_items) LOOP
    v_norm := lower(regexp_replace(COALESCE(it->>'reference',''), '[^a-zA-Z0-9]', '', 'g'));
    v_amt := ROUND((it->>'amount')::numeric, 2);
    v_ccy := upper(btrim(it->>'currency'));
    p := NULL;
    -- Only payments of the officer's own regulators can be matched.
    SELECT pm.* INTO p FROM public.payments pm
     WHERE lower(regexp_replace(COALESCE(pm.transaction_ref,''), '[^a-zA-Z0-9]', '', 'g')) = v_norm
       AND (v_sa OR public.fee_payment_regulator(pm.id) = ANY (v_regs))
     ORDER BY pm.created_at DESC LIMIT 1;

    IF v_norm = ANY (v_seen) THEN
      v_status := 'EXCEPTION'; v_code := 'DUPLICATE_STATEMENT_LINE'; v_exception := v_exception + 1;
    ELSIF p.id IS NULL THEN
      v_status := 'UNMATCHED'; v_code := 'NO_MATCHING_PAYMENT'; v_unmatched := v_unmatched + 1;
    ELSIF EXISTS (SELECT 1 FROM public.fee_reconciliation_items x
                   WHERE x.payment_id = p.id AND x.status = 'MATCHED') THEN
      v_status := 'EXCEPTION'; v_code := 'ALREADY_RECONCILED'; v_exception := v_exception + 1;
    ELSIF lower(COALESCE(p.status,'')) IN ('cancelled','failed','initiated') THEN
      v_status := 'EXCEPTION'; v_code := 'PAYMENT_NOT_ACTIVE'; v_exception := v_exception + 1;
    ELSIF v_amt <> ROUND(COALESCE(p.amount,0),2) THEN
      v_status := 'EXCEPTION'; v_code := 'AMOUNT_MISMATCH'; v_exception := v_exception + 1;
    ELSIF v_ccy <> upper(COALESCE(p.currency,'')) THEN
      v_status := 'EXCEPTION'; v_code := 'CURRENCY_MISMATCH'; v_exception := v_exception + 1;
    ELSE
      v_status := 'MATCHED'; v_code := NULL; v_matched := v_matched + 1;
    END IF;
    v_seen := v_seen || v_norm;

    INSERT INTO public.fee_reconciliation_items(run_id, external_reference, external_amount,
      external_currency, external_date, payment_id, assessment_id, status, exception_code, notes)
    VALUES (v_run, btrim(it->>'reference'), v_amt, v_ccy,
            NULLIF(btrim(COALESCE(it->>'value_date','')),'')::date, p.id,
            (SELECT fa.id FROM public.fee_assessments fa
              WHERE fa.application_id = p.application_id AND fa.status <> 'VOID' LIMIT 1),
            v_status, v_code, NULLIF(btrim(COALESCE(it->>'notes','')),''));
  END LOOP;

  UPDATE public.fee_reconciliation_runs
     SET total_items = v_matched + v_unmatched + v_exception, matched_items = v_matched,
         unmatched_items = v_unmatched, exception_items = v_exception
   WHERE id = v_run;

  INSERT INTO public.audit_logs(user_id, action, entity_type, entity_id, new_value)
  VALUES (v_uid, 'fee.reconciliation.ingested', 'fee_reconciliation_run', v_run,
          jsonb_build_object('source', v_source, 'statement_reference', v_stmt,
                             'matched', v_matched, 'unmatched', v_unmatched, 'exceptions', v_exception));

  RETURN jsonb_build_object('run_id', v_run, 'matched', v_matched, 'unmatched', v_unmatched,
                            'exceptions', v_exception);
END $function$;

CREATE OR REPLACE FUNCTION public.fee_refund_can_read(_payment_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT auth.uid() IS NOT NULL AND (
    public.is_super_admin(auth.uid())
    OR EXISTS (SELECT 1 FROM public.payments p WHERE p.id = _payment_id AND p.user_id = auth.uid())
    OR ((public.has_permission(auth.uid(),'fee_management','view') OR public.has_permission(auth.uid(),'fee_management','edit'))
        AND public.sec_actor_covers_regulators(auth.uid(), ARRAY[public.fee_payment_regulator(_payment_id)], ARRAY['fee_management'])));
$function$;

CREATE OR REPLACE FUNCTION public.fee_waiver_can_read(_assessment_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT auth.uid() IS NOT NULL AND (
    public.is_super_admin(auth.uid())
    OR ((public.has_permission(auth.uid(),'fee_management','view') OR public.has_permission(auth.uid(),'fee_management','edit'))
        AND public.sec_actor_covers_regulators(auth.uid(),
              ARRAY[(SELECT a.regulator_id FROM public.fee_assessments fa
                       JOIN public.applications a ON a.id = fa.application_id
                      WHERE fa.id = _assessment_id)], ARRAY['fee_management'])));
$function$;

CREATE OR REPLACE FUNCTION public.finalize_complaint_with_attachments(p_complaint_id uuid, p_file_upload_ids uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true),'')::jsonb->>'role','');
  v_trusted boolean := (v_uid IS NULL AND v_role IN ('service_role',''));
  v_complaint record;
  v_file record;
  v_results jsonb := '[]'::jsonb;
  v_linked int := 0;
  v_failed int := 0;
  v_id uuid;
BEGIN
  IF v_uid IS NULL AND NOT v_trusted THEN
    RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'AUTH_REQUIRED';
  END IF;

  SELECT id, regulator_id, complainant_id, licensee_id, intake_source, investigator_id, internal_created_by, license_holder_id
    INTO v_complaint
    FROM public.complaints
   WHERE id = p_complaint_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'COMPLAINT_NOT_FOUND';
  END IF;

  -- Trusted server-side public intake may only finalise public complaints.
  IF v_trusted THEN
    IF coalesce(v_complaint.intake_source,'') NOT IN ('public','consumer_portal') THEN
      RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'NOT_AUTHORIZED_FOR_COMPLAINT';
    END IF;
  -- DEF-E4-24 (owner conditions, 2 Dec 2026). The role value "staff" never existed, and the legacy
  -- "admin" role alone no longer opens any complaint. A signed-in caller is accepted only as:
  --   1. the complainant of this complaint;
  --   2. a Super Administrator;
  --   3. internal staff inside the complaint's regulator scope who also investigate it, captured it,
  --      or may edit it within their complaint scope;
  --   4. an institution user with a current link to an institution that has an open information
  --      request or open representation invitation on this complaint. Belonging to the institution
  --      alone is not enough.
  -- The whole test is null-safe: an undecided result refuses.
  ELSIF NOT COALESCE(
    v_complaint.complainant_id IS NOT DISTINCT FROM v_uid
    OR public.is_super_admin(v_uid)
    OR (public.is_internal_staff(v_uid)
        AND CASE
              WHEN v_complaint.regulator_id IS NOT NULL
                THEN public.sec_actor_covers_regulators(v_uid, ARRAY[v_complaint.regulator_id], ARRAY['complaint_management'])
              WHEN v_complaint.license_holder_id IS NOT NULL
                THEN public.sec_actor_covers_entity(v_uid, v_complaint.license_holder_id, ARRAY['complaint_management'])
              ELSE v_complaint.internal_created_by IS NOT DISTINCT FROM v_uid
            END
        AND (
          (v_complaint.investigator_id IS NOT DISTINCT FROM v_uid
             AND public.has_permission(v_uid, 'complaint_management', 'view'))
          OR (v_complaint.internal_created_by IS NOT DISTINCT FROM v_uid
             AND public.has_permission(v_uid, 'complaint_management', 'create'))
          OR public.has_scoped_permission(v_uid, 'complaint_management', 'edit', v_complaint.id,
               v_complaint.license_holder_id,
               (SELECT l.sector_id FROM public.licensees l WHERE l.id = v_complaint.license_holder_id),
               v_complaint.complainant_id)))
    OR (NOT public.is_internal_staff(v_uid) AND EXISTS (
          SELECT 1 FROM public.entity_user_access eua
           WHERE eua.user_id = v_uid
             AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)
             AND (EXISTS (SELECT 1 FROM public.complaint_rfis r
                           WHERE r.complaint_id = v_complaint.id AND r.licensee_id = eua.entity_id
                             AND r.status = 'open' AND r.dispatched_at IS NOT NULL AND r.closed_at IS NULL)
               OR EXISTS (SELECT 1 FROM public.complaint_representations cr
                           WHERE cr.complaint_id = v_complaint.id AND cr.licensee_id = eua.entity_id
                             AND cr.status = 'OPEN' AND cr.closed_at IS NULL))))
  , false) THEN
    RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'NOT_AUTHORIZED_FOR_COMPLAINT';
  END IF;

  IF p_file_upload_ids IS NULL OR array_length(p_file_upload_ids, 1) IS NULL THEN
    RETURN jsonb_build_object('linked', 0, 'failed', 0, 'results', '[]'::jsonb);
  END IF;

  FOREACH v_id IN ARRAY p_file_upload_ids LOOP
    BEGIN
      SELECT id, uploaded_by, file_name, entity_type, entity_id, is_quarantined
        INTO v_file
        FROM public.file_uploads
       WHERE id = v_id
       FOR UPDATE;

      IF NOT FOUND THEN
        v_failed := v_failed + 1;
        v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', false, 'error', 'FILE_NOT_FOUND');
        CONTINUE;
      END IF;

      IF NOT v_trusted AND v_file.uploaded_by IS DISTINCT FROM v_uid THEN
        v_failed := v_failed + 1;
        v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', false, 'error', 'NOT_FILE_OWNER');
        CONTINUE;
      END IF;

      IF v_file.is_quarantined THEN
        v_failed := v_failed + 1;
        v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', false, 'error', 'FILE_QUARANTINED');
        CONTINUE;
      END IF;

      IF v_file.entity_type IS NOT NULL AND v_file.entity_type NOT IN ('complaint','general','staging')
         OR (v_file.entity_type = 'complaint' AND v_file.entity_id IS NOT NULL AND v_file.entity_id <> p_complaint_id::text)
      THEN
        v_failed := v_failed + 1;
        v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', false, 'error', 'FILE_ALREADY_LINKED');
        CONTINUE;
      END IF;

      IF EXISTS (
        SELECT 1 FROM public.complaint_evidence
         WHERE complaint_id = p_complaint_id AND file_upload_id = v_id
      ) THEN
        v_linked := v_linked + 1;
        v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', true, 'idempotent', true);
        CONTINUE;
      END IF;

      INSERT INTO public.complaint_evidence (complaint_id, file_upload_id, label, uploaded_by, finalized_at)
      VALUES (p_complaint_id, v_id, v_file.file_name, v_uid, now());

      UPDATE public.file_uploads
         SET entity_type = 'complaint',
             entity_id = p_complaint_id::text,
             updated_at = now()
       WHERE id = v_id;

      v_linked := v_linked + 1;
      v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', true);
    EXCEPTION WHEN OTHERS THEN
      v_failed := v_failed + 1;
      v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', false, 'error', SQLERRM);
    END;
  END LOOP;

  RETURN jsonb_build_object('linked', v_linked, 'failed', v_failed, 'results', v_results);
END;
$function$;

CREATE OR REPLACE FUNCTION public.fp_my_regulators()
 RETURNS TABLE(id uuid, name text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT r.id, r.name::text
    FROM public.regulators r
   WHERE auth.uid() IS NOT NULL
     AND public.is_internal_staff(auth.uid())
     AND ( (public.is_super_admin(auth.uid()) AND lower(COALESCE(r.status::text,'active')) = 'active')
        OR r.id = ANY(public.sec_user_regulators(auth.uid(), ARRAY['fit_and_proper'])) )
   ORDER BY r.name;
$function$;

CREATE OR REPLACE FUNCTION public.fp_caller_reads_any(_user uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF _user IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;
  -- own record, or a record this person created or submitted
  IF EXISTS (SELECT 1 FROM public.fp_individuals fi WHERE fi.user_id = _user OR fi.created_by = _user) THEN RETURN true; END IF;
  IF EXISTS (SELECT 1 FROM public.fp_assessments a WHERE a.submitted_by = _user OR a.created_by = _user) THEN RETURN true; END IF;
  -- staff read only records of a regulator they cover (fp_row_in_scope)
  IF public.fp_is_staff(_user) AND cardinality(public.sec_user_regulators(_user, ARRAY['fit_and_proper'])) = 0 THEN RETURN false; END IF;
  IF public.has_permission(_user, 'fit_and_proper', 'view_all_entities')
     OR public.has_permission(_user, 'fit_and_proper', 'edit')
     OR public.has_permission(_user, 'fit_and_proper', 'workflow_action') THEN
    RETURN true;
  END IF;
  IF NOT public.has_permission(_user, 'fit_and_proper', 'view') THEN RETURN false; END IF;
  -- view only: needs an institution assignment (any function, any date: a superset of
  -- user_has_entity_assignment) on an institution that has a Fit & Proper record
  RETURN EXISTS (
    SELECT 1 FROM (
      SELECT a.entity_id AS id FROM public.entity_supervision_assignments a
       WHERE a.lead_supervisor_user_id = _user OR a.alternate_supervisor_user_id = _user OR a.supervisor_id = _user
      UNION
      SELECT l.id FROM public.licensees l
       WHERE l.lead_regulator_id = _user OR l.regulator_officer_id = _user OR l.alternate_regulator_id = _user
    ) e
    WHERE EXISTS (SELECT 1 FROM public.fp_individual_roles r WHERE r.licensee_id = e.id)
       OR EXISTS (SELECT 1 FROM public.fp_assessments fa WHERE fa.licensee_id = e.id)
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.fp_committee_create(_name text, _quorum integer, _approval_threshold_pct numeric, _description text DEFAULT NULL::text, _regulator_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _row record; _uid uuid := auth.uid(); _regs uuid[];
BEGIN
  PERFORM public.enforce_permission('fit_and_proper_committee','create');
  -- A committee always belongs to a regulator the creator is authorised for.
  IF _uid IS NOT NULL AND NOT public.is_super_admin(_uid) THEN
    _regs := public.sec_user_regulators(_uid, ARRAY['fit_and_proper']);
    IF _regulator_id IS NULL AND cardinality(_regs) = 1 THEN _regulator_id := _regs[1]; END IF;
    IF _regulator_id IS NULL THEN
      RAISE EXCEPTION 'choose the regulator this committee belongs to' USING ERRCODE='22023';
    END IF;
    IF NOT (_regulator_id = ANY (_regs)) THEN
      RAISE EXCEPTION 'this regulator is outside your authorised scope' USING ERRCODE='42501';
    END IF;
  END IF;
  IF COALESCE(btrim(_name),'') = '' THEN
    RAISE EXCEPTION 'committee name is required' USING ERRCODE='22023';
  END IF;
  IF _quorum IS NULL OR _quorum < 1 THEN
    RAISE EXCEPTION 'quorum must be at least 1' USING ERRCODE='22023';
  END IF;
  IF _approval_threshold_pct IS NULL OR _approval_threshold_pct <= 0 OR _approval_threshold_pct > 100 THEN
    RAISE EXCEPTION 'approval threshold must be between 1 and 100 percent' USING ERRCODE='22023';
  END IF;

  INSERT INTO public.fp_committees (name, description, regulator_id, quorum, approval_threshold_pct, is_active)
  VALUES (btrim(_name), NULLIF(btrim(COALESCE(_description,'')),''), _regulator_id,
          _quorum, _approval_threshold_pct, true)
  RETURNING * INTO _row;

  PERFORM public.fp_audit_event(
    'fp.committee.created','fp_committee',_row.id, NULL,
    jsonb_build_object('name',_row.name,'quorum',_quorum,'approval_threshold_pct',_approval_threshold_pct,
                       'regulator_id',_regulator_id),
    jsonb_build_object('committee_id',_row.id),NULL,'CREATE');
  RETURN to_jsonb(_row);
END; $function$;

CREATE OR REPLACE FUNCTION public.fp_committee_readable(_user uuid, _committee_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _user IS NOT NULL AND (
    public.is_super_admin(_user)
    OR (public.is_internal_staff(_user) AND EXISTS (
          SELECT 1 FROM public.fp_committees c
           WHERE c.id = _committee_id
             AND ( (c.regulator_id IS NOT NULL AND c.regulator_id = ANY(public.sec_user_regulators(_user, ARRAY['fit_and_proper'])))
                OR (c.regulator_id IS NULL AND EXISTS (
                      SELECT 1 FROM public.fp_committee_members m
                       WHERE m.committee_id = c.id AND m.user_id = _user AND m.is_active)) ))));
$function$;

CREATE OR REPLACE FUNCTION public.fp_stamp_regulator()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE uid uuid := auth.uid(); regs uuid[];
BEGIN
  IF NEW.regulator_id IS NOT NULL THEN RETURN NEW; END IF;
  IF TG_ARGV[0] = 'assessment' THEN
    regs := COALESCE(NULLIF(public.sec_entity_regulators(NEW.licensee_id), '{}'::uuid[]),
                     public.fp_individual_regulators(NEW.individual_id));
    IF cardinality(regs) = 1 THEN NEW.regulator_id := regs[1]; END IF;
  ELSIF TG_ARGV[0] = 'determination' THEN
    regs := public.fp_assessment_regulators(NEW.assessment_id);
    IF cardinality(COALESCE(regs,'{}'::uuid[])) = 1 THEN NEW.regulator_id := regs[1]; END IF;
  ELSIF uid IS NOT NULL AND public.fp_is_staff(uid) AND NOT public.is_super_admin(uid) THEN
    regs := public.sec_user_regulators(uid, ARRAY['fit_and_proper']);
    IF cardinality(regs) = 1 THEN NEW.regulator_id := regs[1]; END IF;
  END IF;
  RETURN NEW;
END $function$;

CREATE OR REPLACE FUNCTION public.sec_profile_regulator_edit_allowed(_actor uuid, _target uuid, _new_regulator uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _actor = auth.uid()
     AND public.sec_can_manage_user(_actor, _target, 'edit')
     AND _new_regulator IS NOT NULL
     AND _new_regulator = ANY (public.sec_user_regulators(_actor, ARRAY['user_management']));
$function$;

CREATE OR REPLACE FUNCTION public.payment_state(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_app record; p public.payments; v_av jsonb; v_out numeric; v_block text;
        v_reg uuid; v_can_verify boolean; v_verified boolean; v_has_license boolean; v_proofs int := 0;
BEGIN
  IF v_uid IS NULL OR NOT public.fee_can_view_application_finance(v_uid, _application_id) THEN
    RETURN jsonb_build_object('ok', false, 'code', 'FORBIDDEN');
  END IF;
  SELECT a.id, a.status, a.regulator_id, a.request_kind INTO v_app FROM public.applications a WHERE a.id = _application_id;
  IF v_app.id IS NULL THEN RETURN jsonb_build_object('ok', false, 'code', 'FORBIDDEN'); END IF;
  v_reg := v_app.regulator_id;

  -- The attempt that matters now: settled, else awaiting Finance, else in progress, else the latest.
  SELECT * INTO p FROM public.payments pp
   WHERE pp.application_id = _application_id AND pp.status <> 'cancelled'
   ORDER BY (lower(pp.status) IN ('completed','success','paid','verified')) DESC,
            (pp.status = 'pending_verification') DESC,
            (pp.status IN ('awaiting_proof','initiated','held_duplicate')) DESC,
            pp.created_at DESC
   LIMIT 1;
  IF p.id IS NOT NULL THEN SELECT count(*) INTO v_proofs FROM public.payment_attachments WHERE payment_id = p.id; END IF;

  v_av := public.payment_gateway_availability();
  v_out := public.payment_application_outstanding(_application_id);
  v_verified := public.payment_finance_verified_in_full(_application_id);
  v_has_license := EXISTS (SELECT 1 FROM public.licenses l WHERE l.application_id = _application_id);
  v_block := CASE
    WHEN p.id IS NULL THEN NULL
    WHEN p.finance_status = 'under_reconciliation' THEN 'UNDER_RECONCILIATION'
    WHEN lower(p.status) IN ('completed','success','paid','verified') THEN 'ALREADY_PAID'
    WHEN p.status = 'pending_verification' THEN 'AWAITING_FINANCE'
    WHEN p.status = 'awaiting_proof' THEN 'PROOF_REQUIRED'
    WHEN p.mode = 'online' AND p.gateway_status IN ('initiated','pending') THEN 'ONLINE_IN_PROGRESS'
    ELSE NULL END;
  v_can_verify := public.is_internal_staff_user(v_uid) AND (public.is_super_admin(v_uid)
        OR (public.has_permission(v_uid, 'fee_management', 'verify_payment') AND v_reg IS NOT NULL
            AND public.sec_actor_covers_regulators(v_uid, ARRAY[v_reg], ARRAY['fee_management'])));

  RETURN jsonb_build_object(
    'ok', true,
    'application_status', v_app.status,
    'outstanding', v_out,
    'online', jsonb_build_object('available', COALESCE((v_av->>'available')::boolean, false), 'reason', v_av->>'reason', 'provider', v_av->>'provider'),
    'new_attempt_blocked', COALESCE(v_block, CASE WHEN EXISTS (SELECT 1 FROM public.payments px WHERE px.application_id = _application_id AND px.finance_status = 'under_reconciliation') THEN 'UNDER_RECONCILIATION' END),
    'simulation_available', public.payment_simulation_allowed(v_uid, _application_id),
    'online_quote', public.payment_charge_quote(v_out, (SELECT fa.currency FROM public.fee_assessments fa WHERE fa.application_id = _application_id AND fa.status <> 'VOID' ORDER BY fa.assessed_at DESC LIMIT 1)),
    'submission_eligible', public.payment_submission_eligible(_application_id),
    'finance_verified_in_full', v_verified,
    'awaiting_payment_verification', (v_app.status = 'approved' AND NOT v_verified AND NOT v_has_license
                                      AND COALESCE(v_app.request_kind,'INITIAL') <> 'POST_LICENSE'),
    'can_verify', v_can_verify AND p.id IS NOT NULL AND p.user_id <> v_uid,
    'attempt', CASE WHEN p.id IS NULL THEN NULL ELSE jsonb_build_object(
      'id', p.id, 'mode', COALESCE(p.mode, p.payment_channel), 'status', p.status, 'amount', p.amount, 'currency', p.currency,
      'payment_method', p.payment_method, 'offline_method', p.offline_method, 'reference', p.transaction_ref,
      'bank_name', p.bank_name, 'payment_date', p.payment_date, 'declared_at', p.declared_at, 'paid_at', p.paid_at,
      'proof_count', v_proofs,
      'gateway_status', p.gateway_status, 'gateway_label', p.gateway_label, 'gateway_environment', p.gateway_environment,
      'gateway_reference', p.gateway_reference, 'gateway_confirmed_at', p.gateway_confirmed_at,
      'finance_status', COALESCE(p.finance_status,
          CASE WHEN p.created_at < public.payment_finance_cutover() AND lower(p.status) IN ('completed','success','paid','verified') THEN 'legacy'
               WHEN lower(p.status) IN ('completed','success','paid','verified') THEN 'pending' END),
      'finance_decided_at', p.finance_decided_at, 'finance_reason', p.finance_reason,
      'created_at', p.created_at,
      'gateway_provider', p.gateway_provider, 'gateway_order_id', p.gateway_order_id, 'gateway_capture_id', p.gateway_capture_id,
      'charge_amount', p.charge_amount, 'charge_currency', p.charge_currency, 'charge_fx_rate', p.charge_fx_rate,
      'gateway_fee_amount', p.gateway_fee_amount, 'gateway_fee_currency', p.gateway_fee_currency,
      'is_simulation', p.is_simulation, 'is_gateway_test', p.is_gateway_test, 'simulation_state', p.simulation_state,
      'reversal_state', p.gateway_reversal_state, 'reversed_at', p.gateway_reversed_at,
      'is_own', p.user_id = v_uid) END);
END $function$;

CREATE OR REPLACE FUNCTION public.sec_staff_portfolio_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE uid uuid := auth.uid();
BEGIN
  IF uid IS NULL OR public.is_super_admin(uid) THEN RETURN NEW; END IF;
  IF NEW.user_id = uid THEN
    RAISE EXCEPTION 'own_portfolio_refused' USING ERRCODE = '42501';
  END IF;
  IF NEW.regulator_id IS NULL OR NOT (NEW.regulator_id = ANY (public.sec_user_regulators(uid, ARRAY['user_management']))) THEN
    RAISE EXCEPTION 'portfolio_regulator_out_of_scope' USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END $function$;

CREATE OR REPLACE FUNCTION public.thematic_review_in_scope(_uid uuid, _review_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _uid IS NOT NULL AND (
    public.is_super_admin(_uid)
    OR COALESCE((
      SELECT NOT public.has_external_role(_uid) AND (
        CASE WHEN tr.regulator_id IS NULL
                  AND NOT EXISTS (SELECT 1 FROM public.thematic_review_entities e WHERE e.review_id = tr.id)
             THEN COALESCE(_uid = tr.created_by, false) OR COALESCE(_uid = tr.lead_officer_id, false)
                  OR COALESCE(_uid = tr.closure_approver_id, false)
             ELSE (tr.regulator_id IS NULL OR public.sec_actor_covers_regulators(_uid, ARRAY[tr.regulator_id], ARRAY['prudential_supervision','inspection_management','market_conduct']))
                  AND NOT EXISTS (
                    SELECT 1 FROM public.thematic_review_entities e
                     WHERE e.review_id = tr.id
                       AND NOT public.sec_actor_covers_regulators(_uid, public.sec_entity_regulators(e.licensee_id), ARRAY['prudential_supervision','inspection_management','market_conduct']))
        END)
      FROM public.thematic_reviews tr WHERE tr.id = _review_id), false));
$function$;

CREATE OR REPLACE FUNCTION public.thematic_review_scope_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid(); _j jsonb; _rid uuid;
BEGIN
  IF _uid IS NULL OR public.is_trusted_service_request() OR public.is_super_admin(_uid) THEN
    RETURN COALESCE(NEW, OLD);
  END IF;
  IF TG_OP = 'DELETE' THEN _j := to_jsonb(OLD); ELSE _j := to_jsonb(NEW); END IF;
  _rid := CASE WHEN TG_TABLE_NAME = 'thematic_reviews' THEN (_j->>'id')::uuid ELSE (_j->>'review_id')::uuid END;
  IF NOT EXISTS (SELECT 1 FROM public.thematic_reviews WHERE id = _rid) THEN
    RETURN COALESCE(NEW, OLD);
  END IF;
  IF NOT public.thematic_review_in_scope(_uid, _rid) THEN
    RAISE EXCEPTION 'out_of_scope: this thematic review is outside your regulator scope' USING ERRCODE='42501';
  END IF;
  IF TG_TABLE_NAME = 'thematic_review_entities' AND TG_OP <> 'DELETE'
     AND NOT public.sec_actor_covers_regulators(_uid, public.sec_entity_regulators((_j->>'licensee_id')::uuid), ARRAY['prudential_supervision','inspection_management','market_conduct']) THEN
    RAISE EXCEPTION 'out_of_scope: this institution is outside your regulator scope and cannot be added to the review' USING ERRCODE='42501';
  END IF;
  RETURN COALESCE(NEW, OLD);
END $function$;

CREATE OR REPLACE FUNCTION public.fp_staff_covers(_user uuid, _regulators uuid[], _any boolean DEFAULT false)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _user IS NOT NULL AND (
    public.is_super_admin(_user)
    OR (NOT public.staff_module_ended(_user,'fit_and_proper') AND cardinality(COALESCE(_regulators,'{}'::uuid[])) > 0
        AND CASE WHEN _any THEN _regulators && public.sec_user_regulators(_user, ARRAY['fit_and_proper'])
                 ELSE _regulators <@ public.sec_user_regulators(_user, ARRAY['fit_and_proper']) END));
$function$;

CREATE OR REPLACE FUNCTION public.fp_regulator_visible(_row_regulator_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(auth.uid())
      OR (NOT public.staff_module_ended(auth.uid(),'fit_and_proper') AND _row_regulator_id IS NOT NULL
          AND _row_regulator_id = ANY(public.sec_user_regulators(auth.uid(), ARRAY['fit_and_proper'])));
$function$;

CREATE OR REPLACE FUNCTION public.complaint_read_within_portfolio(_uid uuid, _regulator_id uuid, _licensee_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  fn uuid := public.staff_module_function('complaint_management');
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

  IF public.staff_module_ended(_uid,'complaint_management') THEN RETURN false; END IF;

  -- No applicable portfolio: home regulator, matching-function portfolio,
  -- or regulators explicitly scoped on the role. No regulator means no reach.
  regs := public.sec_user_regulators(_uid, ARRAY['complaint_management'])
          || COALESCE(ARRAY(
               SELECT x::uuid FROM jsonb_array_elements_text(
                 public.user_regulator_scope_for(_uid, 'complaint_management', 'view') -> 'regulators') x), '{}'::uuid[]);
  IF cardinality(regs) = 0 THEN RETURN false; END IF;
  RETURN _regulator_id IS NULL OR _regulator_id = ANY (regs);
END;
$function$;

CREATE OR REPLACE FUNCTION public.payment_finance_can_read(_uid uuid, _payment_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _uid IS NOT NULL
     AND public.has_permission(_uid, 'fee_management', 'verify_payment')
     AND NOT EXISTS (SELECT 1 FROM public.payments pr WHERE pr.id=_payment_id AND pr.application_id IS NOT NULL AND NOT public.application_finance_within_responsibility(_uid,pr.application_id))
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
          AND public.sec_actor_covers_regulators(_uid, ARRAY[COALESCE(a.regulator_id, ea.penalty_regulator_id)], ARRAY['fee_management'])
     );
$function$;

CREATE OR REPLACE FUNCTION public.fee_arrears_report(_regulator_id uuid DEFAULT NULL::uuid, _as_of date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_sa boolean := public.is_super_admin(auth.uid());
  v_regs uuid[] := public.sec_user_regulators(auth.uid(), ARRAY['fee_management']);
  v_as_of date := COALESCE(_as_of, CURRENT_DATE);
  v_out jsonb;
BEGIN
  IF v_uid IS NULL OR NOT (v_sa OR ((public.has_permission(v_uid,'fee_management','view')
                                     OR public.has_permission(v_uid,'fee_management','edit'))
                                    AND cardinality(v_regs) > 0)) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF _regulator_id IS NOT NULL AND NOT v_sa AND NOT (_regulator_id = ANY (v_regs)) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF v_as_of > CURRENT_DATE THEN
    RAISE EXCEPTION 'INVALID_AS_OF_DATE' USING ERRCODE='22023';
  END IF;

  WITH scoped AS (
    SELECT fa.id, fa.assessment_number, upper(fa.currency) AS currency, fa.assessed_total, fa.assessed_at,
           COALESCE(fa.request_kind, 'INITIAL') AS request_kind, fa.matter_kind,
           a.id AS application_id, a.application_number, a.status AS application_status,
           a.regulator_id, rg.name AS regulator_name, a.entity_id,
           COALESCE(NULLIF(btrim(le.name),''), NULLIF(btrim(pl.entity_name),''), NULLIF(btrim(pl.full_name),''), NULLIF(btrim(pr.full_name),''), NULLIF(btrim(pr.email),''), 'Not recorded') AS party_name,
           ((fa.assessed_at AT TIME ZONE 'UTC')::date
              + COALESCE((SELECT max(b.due_days) FROM public.fee_assessment_lines l
                            JOIN public.license_fee_bindings b ON b.id = l.binding_id
                           WHERE l.assessment_id = fa.id), 0)) AS due_date,
           COALESCE((SELECT ROUND(GREATEST(sum(l.amount),0),2) FROM public.fee_ledger_entries l
                      WHERE l.assessment_id = fa.id
                        AND (l.created_at AT TIME ZONE 'UTC')::date <= v_as_of), 0) AS outstanding,
           COALESCE((SELECT ROUND(sum(p.amount),2) FROM public.payments p
                      WHERE p.application_id = a.id AND p.status = 'pending_verification'), 0) AS awaiting_finance
      FROM public.fee_assessments fa
      JOIN public.applications a ON a.id = fa.application_id
      LEFT JOIN public.regulators rg ON rg.id = a.regulator_id
      LEFT JOIN public.licensees le ON le.id = a.entity_id
      LEFT JOIN public.profiles pr ON pr.id = a.applicant_id
      LEFT JOIN public.pre_license_users pl ON pl.id = a.applicant_id
     WHERE fa.status <> 'VOID'
       AND (fa.assessed_at AT TIME ZONE 'UTC')::date <= v_as_of
       AND (_regulator_id IS NULL OR a.regulator_id = _regulator_id)
       AND (v_sa OR (a.regulator_id = ANY (v_regs) AND public.application_finance_within_responsibility(v_uid,a.id)))
  ), unpaid AS (
    SELECT s.*, (v_as_of - s.due_date) AS days_overdue,
           public.fee_age_bucket(v_as_of - s.due_date) AS bucket
      FROM scoped s WHERE s.outstanding > 0
  ), open_items AS (
    SELECT * FROM unpaid WHERE lower(COALESCE(application_status,'')) NOT IN ('cancelled','withdrawn','rejected')
  ), alloc AS (
    -- Scope follows the application's regulator; the stamped regulator is used only when the
    -- allocation has no application, so a record moved between regulators never shows twice.
    SELECT COALESCE(ap.regulator_id, al.regulator_id) AS regulator_id, upper(al.currency) AS currency,
           al.amount, al.base_amount, al.base_currency, al.reporting_amount, al.reporting_currency,
           -- Money paid back out of this payment for this fee, up to the position date.
           LEAST(al.amount, COALESCE((SELECT sum(l.amount) FROM public.fee_ledger_entries l
                      WHERE l.entry_type = 'REFUND' AND l.payment_id = al.payment_id
                        AND l.assessment_id = al.assessment_id
                        AND (l.created_at AT TIME ZONE 'UTC')::date <= v_as_of), 0)) AS refunded
      FROM public.fee_payment_allocations al
      LEFT JOIN public.fee_assessments fa ON fa.id = al.assessment_id
      LEFT JOIN public.applications ap ON ap.id = fa.application_id
     WHERE al.reversed_at IS NULL
       AND (al.allocated_at AT TIME ZONE 'UTC')::date <= v_as_of
       AND (_regulator_id IS NULL OR COALESCE(ap.regulator_id, al.regulator_id) = _regulator_id)
       AND (v_sa OR (COALESCE(ap.regulator_id, al.regulator_id) = ANY (v_regs) AND public.application_finance_within_responsibility(v_uid,ap.id)))
  )
  SELECT jsonb_build_object(
    'as_of', v_as_of,
    'generated_at', now(),
    'row_count', (SELECT count(*) FROM open_items),
    'excluded_closed', (SELECT count(*) FROM unpaid) - (SELECT count(*) FROM open_items),
    'rows', COALESCE((SELECT jsonb_agg(to_jsonb(r) ORDER BY r.days_overdue DESC, r.assessment_number)
                        FROM (SELECT o.id AS assessment_id, o.assessment_number, o.application_id, o.application_number,
                                     o.application_status, o.request_kind, o.matter_kind, o.regulator_name,
                                     o.party_name, o.entity_id, o.currency, o.assessed_total, o.outstanding,
                                     o.awaiting_finance, o.assessed_at, o.due_date, o.days_overdue, o.bucket
                                FROM open_items o ORDER BY o.days_overdue DESC, o.assessment_number LIMIT 500) r), '[]'::jsonb),
    'totals_by_currency', COALESCE((SELECT jsonb_agg(to_jsonb(t) ORDER BY t.currency)
                        FROM (SELECT o.currency, count(*) AS assessments, ROUND(sum(o.outstanding),2) AS outstanding,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'CURRENT'),0),2) AS current,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'D1_30'),0),2) AS d1_30,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'D31_60'),0),2) AS d31_60,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'D61_90'),0),2) AS d61_90,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'D90_PLUS'),0),2) AS d90_plus
                                FROM open_items o GROUP BY o.currency) t), '[]'::jsonb),
    'balances_by_party', COALESCE((SELECT jsonb_agg(to_jsonb(b) ORDER BY b.outstanding DESC, b.party_name)
                        FROM (SELECT o.party_name, o.entity_id, o.regulator_name, o.currency, count(*) AS assessments,
                                     ROUND(sum(o.outstanding),2) AS outstanding, max(o.days_overdue) AS oldest_days_overdue
                                FROM open_items o GROUP BY o.party_name, o.entity_id, o.regulator_name, o.currency
                               ORDER BY sum(o.outstanding) DESC LIMIT 200) b), '[]'::jsonb),
    'collections', COALESCE((SELECT jsonb_agg(to_jsonb(c) ORDER BY c.regulator_name, c.currency)
                        FROM (SELECT COALESCE(rg.name,'Not recorded') AS regulator_name, x.currency,
                                     count(*) AS allocations, ROUND(sum(x.amount),2) AS collected,
                                     ROUND(COALESCE(sum(x.refunded),0),2) AS refunded,
                                     ROUND(sum(x.amount) - COALESCE(sum(x.refunded),0),2) AS net_collected,
                                     mc.base_currency, mc.reporting_currency,
                                     ROUND(COALESCE(sum(CASE WHEN x.base_currency = mc.base_currency THEN x.base_amount
                                                             WHEN x.currency = mc.base_currency THEN x.amount END),0),2) AS base_amount,
                                     ROUND(COALESCE(sum(CASE WHEN x.reporting_currency = mc.reporting_currency THEN x.reporting_amount
                                                             WHEN x.currency = mc.reporting_currency THEN x.amount
                                                             WHEN x.base_currency = mc.reporting_currency THEN x.base_amount END),0),2) AS reporting_amount,
                                     count(*) FILTER (WHERE x.reporting_currency IS DISTINCT FROM mc.reporting_currency
                                                        AND x.currency <> mc.reporting_currency
                                                        AND x.base_currency IS DISTINCT FROM mc.reporting_currency) AS unconverted_allocations
                                FROM alloc x
                                LEFT JOIN public.regulators rg ON rg.id = x.regulator_id
                                CROSS JOIN LATERAL public.monetary_config_resolve(x.regulator_id) mc
                               GROUP BY rg.name, x.currency, mc.base_currency, mc.reporting_currency) c), '[]'::jsonb)
  ) INTO v_out;
  RETURN v_out;
END $function$;

CREATE OR REPLACE FUNCTION public.fee_totals_by_currency(_regulator_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(currency text, assessed numeric, collected numeric)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT upper(x.currency), ROUND(sum(x.assessed),2), ROUND(sum(x.collected),2)
    FROM (
      SELECT a.currency, COALESCE(a.assessed_total,0) AS assessed, 0::numeric AS collected, ap.regulator_id, ap.id AS app
        FROM public.fee_assessments a
        JOIN public.applications ap ON ap.id = a.application_id
       WHERE a.status <> 'VOID'
      UNION ALL
      SELECT al.currency, 0::numeric, COALESCE(al.amount,0), COALESCE(ap2.regulator_id, al.regulator_id), ap2.id
        FROM public.fee_payment_allocations al
        LEFT JOIN public.fee_assessments fa2 ON fa2.id = al.assessment_id
        LEFT JOIN public.applications ap2 ON ap2.id = fa2.application_id
       WHERE al.reversed_at IS NULL
    ) x
   WHERE (_regulator_id IS NULL OR x.regulator_id = _regulator_id)
     AND (public.is_super_admin(auth.uid())
          OR ((public.has_permission(auth.uid(),'fee_management','view') OR public.has_permission(auth.uid(),'fee_management','edit'))
              AND x.regulator_id = ANY (public.sec_user_regulators(auth.uid(), ARRAY['fee_management'])) AND public.application_finance_within_responsibility(auth.uid(),x.app)))
   GROUP BY 1 ORDER BY 1;
$function$;

CREATE OR REPLACE FUNCTION public.payment_finance_decide(_payment_id uuid, _decision text, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  p public.payments; v_prev public.payments;
  v_app record; v_reg uuid; v_settled boolean; v_cur text; v_reason text := NULLIF(btrim(COALESCE(_reason,'')),'');
  v_proofs int; v_invoice jsonb; v_prov jsonb; v_ref text; v_route text; v_payload jsonb; v_receipt text;
  v_can boolean;
BEGIN
  SELECT NULL::uuid AS id, NULL::text AS status, NULL::uuid AS regulator_id, NULL::text AS application_number,
         NULL::uuid AS applicant_id, NULL::text AS request_kind INTO v_app;
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'code','UNAUTHORIZED','message','You must be signed in.');
  END IF;
  IF _decision IS NULL OR _decision NOT IN ('verify','not_received','flag_discrepancy') THEN
    RETURN jsonb_build_object('ok', false, 'code','INVALID','message','Choose Verify Payment or Mark as Not Received.');
  END IF;

  SELECT * INTO p FROM public.payments WHERE id = _payment_id FOR UPDATE;
  IF p.id IS NOT NULL AND p.application_id IS NOT NULL THEN
    SELECT a.id, a.status, a.regulator_id, a.application_number, a.applicant_id, a.request_kind
      INTO v_app FROM public.applications a WHERE a.id = p.application_id;
    v_reg := v_app.regulator_id;
  ELSIF p.id IS NOT NULL AND p.subject_type = 'enforcement_penalty' THEN
    SELECT ea.penalty_regulator_id INTO v_reg FROM public.enforcement_actions ea WHERE ea.id = p.subject_id;
  END IF;

  -- Regulator-scoped Finance authority; unknown and out-of-scope payments are refused identically.
  v_can := public.is_super_admin(v_uid)
        OR (public.has_permission(v_uid, 'fee_management', 'verify_payment')
            AND v_reg IS NOT NULL
            AND public.sec_actor_covers_regulators(v_uid, ARRAY[v_reg], ARRAY['fee_management'])
            AND public.application_finance_within_responsibility(v_uid, p.application_id));
  IF p.id IS NULL OR NOT v_can THEN
    RETURN jsonb_build_object('ok', false, 'code','FORBIDDEN','message','You are not authorised to verify this payment.');
  END IF;
  IF p.user_id = v_uid THEN
    RETURN jsonb_build_object('ok', false, 'code','SELF_VERIFICATION','message','A payment cannot be verified by the person who made it.');
  END IF;

  v_settled := lower(COALESCE(p.status,'')) IN ('success','completed','paid','verified','held_duplicate');
  v_cur := COALESCE(p.finance_status,
                    CASE WHEN v_settled OR p.status = 'pending_verification' THEN 'pending' END);
  v_ref := COALESCE(NULLIF(p.receipt_number,''), p.transaction_ref, v_app.application_number);
  v_route := CASE WHEN p.application_id IS NULL THEN '/payments/' || p.id ELSE '/applications/' || p.application_id END;

  -- Repeats return the stored outcome: no second receipt, notice or institution.
  IF p.finance_status = 'verified' AND _decision = 'verify' THEN
    IF v_app.id IS NOT NULL AND v_app.status = 'approved' AND COALESCE(v_app.request_kind,'INITIAL') <> 'POST_LICENSE'
       AND NOT EXISTS (SELECT 1 FROM public.licenses l WHERE l.application_id = v_app.id) THEN
      BEGIN
        v_prov := public.provision_application_entity(v_app.id);
        IF COALESCE((v_prov->>'success')::boolean, false) THEN PERFORM public.licensing_provisioning_enqueue(v_app.id); END IF;
      EXCEPTION WHEN OTHERS THEN
        v_prov := jsonb_build_object('success', false, 'code', 'PROVISION_FAILED', 'detail', SQLERRM);
      END;
    END IF;
    RETURN jsonb_build_object('ok', true, 'idempotent', true, 'payment_id', p.id, 'finance_status', p.finance_status,
      'status', p.status, 'decided_at', p.finance_decided_at, 'provision', v_prov);
  END IF;
  IF p.finance_status = 'not_received' AND _decision = 'not_received' THEN
    RETURN jsonb_build_object('ok', true, 'idempotent', true, 'payment_id', p.id, 'finance_status', p.finance_status,
      'status', p.status, 'decided_at', p.finance_decided_at);
  END IF;
  IF p.finance_status = 'under_reconciliation' AND _decision = 'flag_discrepancy' THEN
    RETURN jsonb_build_object('ok', true, 'idempotent', true, 'payment_id', p.id, 'finance_status', p.finance_status,
      'status', p.status, 'decided_at', p.finance_decided_at);
  END IF;
  IF p.finance_status IN ('verified','not_received') THEN
    RETURN jsonb_build_object('ok', false, 'code','ALREADY_DECIDED', 'finance_status', p.finance_status,
      'message','Finance has already decided this payment.');
  END IF;
  IF v_cur IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'code','INVALID_STATE',
      'message','This payment is not ready for Finance review.');
  END IF;

  v_prev := p;

  IF _decision = 'verify' THEN
    IF p.status = 'pending_verification' THEN
      SELECT count(*) INTO v_proofs FROM public.payment_attachments WHERE payment_id = p.id;
      IF v_proofs = 0 THEN
        RETURN jsonb_build_object('ok', false, 'code','PROOF_REQUIRED',
          'message','Proof of payment must be attached before this payment can be verified.');
      END IF;
      BEGIN
        UPDATE public.payments
           SET finance_status = 'verified', finance_decided_by = v_uid, finance_decided_at = now(), finance_reason = v_reason,
               status = 'completed', verification_status = 'approved', paid_at = COALESCE(paid_at, now()),
               verified_by = v_uid, verified_at = now()
         WHERE id = p.id RETURNING * INTO p;
      EXCEPTION WHEN unique_violation THEN
        RETURN jsonb_build_object('ok', false, 'code','ALREADY_SETTLED',
          'message','Another payment has already settled this application. This declaration cannot also be verified.');
      END;
    ELSIF p.status = 'held_duplicate' THEN
      RETURN jsonb_build_object('ok', false, 'code','HELD_DUPLICATE',
        'message','This payment was received after another payment had settled the application. It is held for reconciliation and cannot be verified against this fee.');
    ELSIF v_settled THEN
      IF NOT public.payment_satisfies_requirement(p.payment_method, p.created_at) THEN
        RETURN jsonb_build_object('ok', false, 'code','SIMULATED_NOT_ACCEPTED',
          'message','A simulated payment cannot be verified as money received.');
      END IF;
      UPDATE public.payments
         SET finance_status = 'verified', finance_decided_by = v_uid, finance_decided_at = now(), finance_reason = v_reason,
             verified_by = COALESCE(verified_by, v_uid), verified_at = COALESCE(verified_at, now())
       WHERE id = p.id RETURNING * INTO p;
    ELSE
      RETURN jsonb_build_object('ok', false, 'code','INVALID_STATE','message','This payment is not ready for Finance review.');
    END IF;

    BEGIN
      v_invoice := public.issue_payment_invoice(p.id, NULL, 0);
    EXCEPTION WHEN OTHERS THEN
      v_invoice := jsonb_build_object('ok', false, 'code', 'NO_RECEIPT');
    END;
    SELECT receipt_number INTO v_receipt FROM public.payment_receipts WHERE payment_id = p.id AND voided_at IS NULL ORDER BY created_at LIMIT 1;

  ELSIF _decision = 'not_received' THEN
    IF v_reason IS NULL OR length(v_reason) < 10 THEN
      RETURN jsonb_build_object('ok', false, 'code','REASON_REQUIRED','message','Give a reason of at least 10 characters.');
    END IF;
    IF p.status <> 'pending_verification' THEN
      RETURN jsonb_build_object('ok', false, 'code','CONFIRMED_PAYMENT_PRESERVED',
        'message','A payment that has been confirmed as received cannot be marked as not received. Hold it for reconciliation instead.');
    END IF;
    UPDATE public.payments
       SET finance_status = 'not_received', finance_decided_by = v_uid, finance_decided_at = now(), finance_reason = v_reason,
           status = 'not_received', verification_status = 'rejected', verified_by = v_uid, verified_at = now()
     WHERE id = p.id RETURNING * INTO p;
    -- The fee stays outstanding; the reference is released so the payer can declare again.
    DELETE FROM public.fee_payment_references WHERE payment_id = p.id;

  ELSE -- flag_discrepancy
    IF v_reason IS NULL OR length(v_reason) < 10 THEN
      RETURN jsonb_build_object('ok', false, 'code','REASON_REQUIRED','message','Give a reason of at least 10 characters.');
    END IF;
    IF NOT v_settled THEN
      RETURN jsonb_build_object('ok', false, 'code','INVALID_STATE',
        'message','Only a payment already confirmed as received can be held for reconciliation.');
    END IF;
    UPDATE public.payments
       SET finance_status = 'under_reconciliation', finance_decided_by = v_uid, finance_decided_at = now(), finance_reason = v_reason
     WHERE id = p.id RETURNING * INTO p;
  END IF;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (v_uid,
          CASE _decision WHEN 'verify' THEN 'payment_finance_verified'
                         WHEN 'not_received' THEN 'payment_finance_not_received'
                         ELSE 'payment_finance_reconciliation_hold' END,
          'payment', p.id::text,
          jsonb_build_object('status', v_prev.status, 'finance_status', v_prev.finance_status, 'gateway_status', v_prev.gateway_status),
          jsonb_build_object('status', p.status, 'finance_status', p.finance_status, 'gateway_status', p.gateway_status,
                             'reason', v_reason, 'application_id', p.application_id, 'regulator_id', v_reg,
                             'amount', p.amount, 'currency', p.currency, 'receipt_number', v_receipt));

  IF _decision IN ('verify','not_received') THEN
    v_payload := jsonb_build_object(
      'application_number', COALESCE(v_app.application_number, ''), 'application_id', p.application_id,
      'amount', p.amount, 'currency', p.currency,
      'payment_reference', COALESCE(p.transaction_ref, ''), 'receipt_number', COALESCE(v_receipt, ''),
      'payment_method', COALESCE(NULLIF(replace(COALESCE(p.offline_method, p.payment_method, ''), '_', ' '), ''), 'payment'),
      'reason', COALESCE(v_reason, ''), 'payer_user_id', p.user_id, 'applicant_id', COALESCE(v_app.applicant_id, p.user_id));
    PERFORM public.notif_enqueue(
      CASE _decision WHEN 'verify' THEN 'payment.finance_verified' ELSE 'payment.finance_not_received' END,
      'payment', p.id, v_ref, v_route, v_payload, 'finance_decision');
  END IF;

  -- Institution creation: approval AND full Finance verification, in either order, exactly once.
  IF _decision = 'verify' AND v_app.id IS NOT NULL AND v_app.status = 'approved'
     AND COALESCE(v_app.request_kind,'INITIAL') <> 'POST_LICENSE' THEN
    BEGIN
      v_prov := public.provision_application_entity(v_app.id);
      IF COALESCE((v_prov->>'success')::boolean, false) THEN
        PERFORM public.licensing_provisioning_enqueue(v_app.id);
        IF NOT COALESCE((v_prov->>'idempotent')::boolean, false) THEN
          INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
          VALUES (v_uid, 'entity_created_after_payment_verification', 'application', v_app.id::text,
                  jsonb_build_object('license_id', v_prov->>'license_id', 'license_number', v_prov->>'license_number',
                                     'licensee_id', v_prov->>'licensee_id', 'payment_id', p.id));
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      v_prov := jsonb_build_object('success', false, 'code', 'PROVISION_FAILED', 'detail', SQLERRM);
      INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
      VALUES (v_uid, 'entity_creation_failed_after_payment_verification', 'application', v_app.id::text,
              jsonb_build_object('detail', SQLERRM, 'payment_id', p.id, 'retry', 'Verify Payment may be repeated safely'));
    END;
  END IF;

  RETURN jsonb_build_object('ok', true, 'payment_id', p.id, 'status', p.status, 'finance_status', p.finance_status,
    'verification_status', p.verification_status, 'decided_at', p.finance_decided_at,
    'invoice', v_invoice, 'provision', v_prov,
    'application_status', v_app.status);
END $function$;

CREATE OR REPLACE FUNCTION public.staff_application_regulators(_user uuid, _area text DEFAULT 'licensing'::text)
 RETURNS uuid[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 SELECT COALESCE(array_agg(DISTINCT x.r),'{}'::uuid[]) FROM (
  SELECT p.regulator_id r FROM public.profiles p WHERE p.id=_user AND p.regulator_id IS NOT NULL
  UNION SELECT sp.regulator_id FROM public.staff_portfolios sp LEFT JOIN public.regulatory_functions f ON f.id=sp.regulatory_function_id
   WHERE sp.user_id=_user AND sp.regulator_id IS NOT NULL AND sp.status='active' AND sp.effective_from<=now() AND (sp.effective_to IS NULL OR sp.effective_to>now()) AND public.staff_portfolio_attaches(sp.id,sp.coverage_mode,sp.regulatory_function_id)
     AND (sp.regulatory_function_id IS NULL OR f.id=public.staff_module_function(CASE _area WHEN 'finance' THEN 'fee_management' WHEN 'fit_and_proper' THEN 'fit_and_proper' ELSE 'license_management' END))
  UNION SELECT v.value_id FROM public.sec_user_roles ur JOIN public.sec_roles ro ON ro.id=ur.role_id AND COALESCE(ro.status,'active')='active'
    JOIN public.sec_role_scopes rs ON rs.role_id=ro.id JOIN public.sec_modules m ON m.id=rs.module_id JOIN public.sec_scope_types st ON st.id=rs.scope_type_id AND st.key='regulator'
    JOIN public.sec_role_scope_values v ON v.role_scope_id=rs.id AND v.value_id IS NOT NULL
   WHERE ur.user_id=_user AND COALESCE(ur.status,'active')='active' AND (ur.effective_from IS NULL OR ur.effective_from<=now()) AND (ur.effective_until IS NULL OR ur.effective_until>=now())
     AND m.key=CASE _area WHEN 'finance' THEN 'fee_management' WHEN 'fit_and_proper' THEN 'fit_and_proper' ELSE 'application_management' END
 ) x $function$;

CREATE OR REPLACE FUNCTION public.notification_regulator_permission_holders(_regulator_id uuid,_module text,_action text)
RETURNS TABLE(user_id uuid,basis text) LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public AS $n$
BEGIN
IF _module='aml_supervision' THEN RETURN QUERY
  WITH attached AS (
    SELECT p.id
      FROM public.profiles p
     WHERE _regulator_id IS NOT NULL
       AND lower(COALESCE(p.status, 'active')) = 'active'
       AND public.is_internal_staff(p.id)
       AND (p.regulator_id = _regulator_id
            OR EXISTS (SELECT 1 FROM public.staff_portfolios sp
                        WHERE sp.user_id = p.id AND sp.regulator_id = _regulator_id
                          AND lower(COALESCE(sp.status, '')) = 'active'
                          AND sp.effective_from <= now()
                          AND (sp.effective_to IS NULL OR sp.effective_to > now()) AND public.staff_portfolio_attaches(sp.id,sp.coverage_mode,sp.regulatory_function_id)))
  ), holders AS (
    SELECT a.id FROM attached a WHERE public.has_permission(a.id, _module, _action)
  ), admins AS (
    SELECT p.id
      FROM public.profiles p
     WHERE _regulator_id IS NOT NULL
       AND p.regulator_id = _regulator_id
       AND lower(COALESCE(p.status, 'active')) = 'active'
       AND p.id IN (SELECT public.notification_recipients_for_role('admin'))
  )
  SELECT h.id, 'permission_holder'::text FROM holders h
  UNION ALL
  SELECT ad.id, 'regulator_admin_fallback'::text FROM admins ad
   WHERE NOT EXISTS (SELECT 1 FROM holders);
ELSE RETURN QUERY
  WITH attached AS (
    SELECT p.id
      FROM public.profiles p
     WHERE _regulator_id IS NOT NULL
       AND lower(COALESCE(p.status, 'active')) = 'active'
       AND public.is_internal_staff(p.id)
       AND _regulator_id=ANY(public.sec_user_regulators(p.id,ARRAY[_module]))
  ), holders AS (
    SELECT a.id FROM attached a WHERE public.has_permission(a.id, _module, _action)
  ), admins AS (
    SELECT p.id
      FROM public.profiles p
     WHERE _regulator_id IS NOT NULL
       AND p.regulator_id = _regulator_id
       AND lower(COALESCE(p.status, 'active')) = 'active'
       AND p.id IN (SELECT public.notification_recipients_for_role('admin'))
  )
  SELECT h.id, 'permission_holder'::text FROM holders h
  UNION ALL
  SELECT ad.id, 'regulator_admin_fallback'::text FROM admins ad
   WHERE NOT EXISTS (SELECT 1 FROM holders);
END IF;
END $n$;
