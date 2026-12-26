DO $preserve$ BEGIN
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM applications t)<>'7f8a8b1b2257eb1bb4cd543c863ac8d9' THEN RAISE EXCEPTION 'data changed: applications'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM licenses t)<>'2c0fbf780dca5d48f93ccbf846c07720' THEN RAISE EXCEPTION 'data changed: licenses'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM profiles t)<>'199ca310e3e52b0fa49621a29c921283' THEN RAISE EXCEPTION 'data changed: profiles'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM staff_portfolios t)<>'25e2712b6247aeeb01f414f9fdfa5fd4' THEN RAISE EXCEPTION 'data changed: staff_portfolios'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM staff_portfolio_scopes t)<>'7f885e76c950ddfb761ba84b5633dcba' THEN RAISE EXCEPTION 'data changed: staff_portfolio_scopes'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM sec_roles t)<>'87afeb4a98c6375abddcbb493f100c3b' THEN RAISE EXCEPTION 'data changed: sec_roles'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY user_id,role_id),'empty')) FROM sec_user_roles t)<>'d54bb2a25e0286cd52d23a3d357b8845' THEN RAISE EXCEPTION 'data changed: sec_user_roles'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM regulators t)<>'c11d9f2c1e4ee244a327d61e5fca92e0' THEN RAISE EXCEPTION 'data changed: regulators'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM sectors t)<>'6ce8b6c79df06f5dac49bf099f5cc6a2' THEN RAISE EXCEPTION 'data changed: sectors'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM approval_steps t)<>'cf339e6ea8bc73d5cfa30cbf6dfbff96' THEN RAISE EXCEPTION 'data changed: approval_steps'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY created_at),'empty')) FROM drizzle.__drizzle_migrations t)<>'52addafd66da4a282c742fb256b48aba' THEN RAISE EXCEPTION 'data changed: drizzle.__drizzle_migrations'; END IF;
RAISE NOTICE 'PASS fingerprints unchanged for 11 record/configuration/permission/history populations'; END $preserve$;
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
  _regs := coalesce(public.sec_user_regulators(_uid), ARRAY[]::uuid[]);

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
     AND NOT public.sec_actor_covers_regulators(v_uid, ARRAY[public.fee_event_regulator(_application_id)]) THEN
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
  IF NOT COALESCE(public.sec_actor_covers_entity(v_uid, _entity_id), false) THEN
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
                   THEN public.sec_actor_covers_entity(_actor, COALESCE(c.license_holder_id, c.licensee_id))
                 WHEN c.regulator_id IS NOT NULL
                   THEN c.regulator_id = ANY (public.sec_user_regulators(_actor))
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
  IF NOT public.sec_actor_covers_entity(v_uid, v_case.entity_id) THEN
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
  IF NOT COALESCE(public.sec_actor_covers_entity(_actor, r.entity_id), false) THEN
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
                 AND public.sec_actor_covers_entity(v_actor, _entity_id)))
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
     AND NOT public.sec_actor_covers_regulators(v_uid, ARRAY[public.fee_event_regulator(_application_id)]) THEN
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
         AND public.sec_actor_covers_regulators(_uid, ARRAY[_regulator_id])));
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
     AND (_regulator_id IS NULL OR NOT public.sec_actor_covers_regulators(auth.uid(), ARRAY[_regulator_id])) THEN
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
          THEN public.sec_actor_covers_regulators(_uid, ARRAY[public.fee_payment_regulator(_payment_id)])
          ELSE EXISTS (SELECT 1 FROM public.fee_reconciliation_runs r
                        WHERE r.id = _run_id
                          AND (r.run_by = _uid
                               OR (cardinality(public.sec_user_regulators(r.run_by)) > 0
                                   AND public.sec_user_regulators(r.run_by) <@ public.sec_user_regulators(_uid))))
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
  v_regs uuid[] := public.sec_user_regulators(auth.uid());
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
                AND (v_sa OR r.run_by = v_uid OR public.sec_user_regulators(r.run_by) && v_regs)) THEN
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
        AND public.sec_actor_covers_regulators(auth.uid(), ARRAY[public.fee_payment_regulator(_payment_id)])));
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
                      WHERE fa.id = _assessment_id)])));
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
                THEN public.sec_actor_covers_regulators(v_uid, ARRAY[v_complaint.regulator_id])
              WHEN v_complaint.license_holder_id IS NOT NULL
                THEN public.sec_actor_covers_entity(v_uid, v_complaint.license_holder_id)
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
        OR r.id = ANY(public.sec_user_regulators(auth.uid())) )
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
  IF public.fp_is_staff(_user) AND cardinality(public.sec_user_regulators(_user)) = 0 THEN RETURN false; END IF;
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
    _regs := public.sec_user_regulators(_uid);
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
             AND ( (c.regulator_id IS NOT NULL AND c.regulator_id = ANY(public.sec_user_regulators(_user)))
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
    regs := public.sec_user_regulators(uid);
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
     AND _new_regulator = ANY (public.sec_user_regulators(_actor));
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
            AND public.sec_actor_covers_regulators(v_uid, ARRAY[v_reg])));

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
CREATE OR REPLACE FUNCTION public.sec_actor_covers_regulators(_actor uuid, _regulators uuid[])
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _actor IS NOT NULL AND (public.is_super_admin(_actor)
      OR (cardinality(public.sec_user_regulators(_actor)) > 0
          AND cardinality(COALESCE(_regulators, '{}'::uuid[])) > 0
          AND _regulators <@ public.sec_user_regulators(_actor)));
$function$;
CREATE OR REPLACE FUNCTION public.sec_actor_covers_entity(_actor uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _actor IS NOT NULL AND _entity_id IS NOT NULL
     AND EXISTS (SELECT 1 FROM public.licensees l WHERE l.id = _entity_id)
     AND (public.is_super_admin(_actor)
          OR (cardinality(public.sec_entity_regulators(_entity_id)) > 0
              AND public.sec_entity_regulators(_entity_id) <@ public.sec_user_regulators(_actor)));
$function$;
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
  IF NEW.regulator_id IS NULL OR NOT (NEW.regulator_id = ANY (public.sec_user_regulators(uid))) THEN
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
             ELSE (tr.regulator_id IS NULL OR public.sec_actor_covers_regulators(_uid, ARRAY[tr.regulator_id]))
                  AND NOT EXISTS (
                    SELECT 1 FROM public.thematic_review_entities e
                     WHERE e.review_id = tr.id
                       AND NOT public.sec_actor_covers_regulators(_uid, public.sec_entity_regulators(e.licensee_id)))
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
     AND NOT public.sec_actor_covers_regulators(_uid, public.sec_entity_regulators((_j->>'licensee_id')::uuid)) THEN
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
        AND CASE WHEN _any THEN _regulators && public.sec_user_regulators(_user)
                 ELSE _regulators <@ public.sec_user_regulators(_user) END));
$function$;
CREATE OR REPLACE FUNCTION public.fp_regulator_visible(_row_regulator_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(auth.uid())
      OR (NOT public.staff_module_ended(auth.uid(),'fit_and_proper') AND _row_regulator_id IS NOT NULL
          AND _row_regulator_id = ANY(public.sec_user_regulators(auth.uid())));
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

  IF public.staff_module_ended(_uid,'complaint_management') THEN RETURN false; END IF;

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
          AND public.sec_actor_covers_regulators(_uid, ARRAY[COALESCE(a.regulator_id, ea.penalty_regulator_id)])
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
  v_regs uuid[] := public.sec_user_regulators(auth.uid());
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
              AND x.regulator_id = ANY (public.sec_user_regulators(auth.uid())) AND public.application_finance_within_responsibility(auth.uid(),x.app)))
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
            AND public.sec_actor_covers_regulators(v_uid, ARRAY[v_reg])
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
     AND (_area='finance' OR sp.regulatory_function_id IS NULL OR f.module_key='license_management' OR (_area='fit_and_proper' AND f.module_key='fit_and_proper'))
  UNION SELECT v.value_id FROM public.sec_user_roles ur JOIN public.sec_roles ro ON ro.id=ur.role_id AND COALESCE(ro.status,'active')='active'
    JOIN public.sec_role_scopes rs ON rs.role_id=ro.id JOIN public.sec_modules m ON m.id=rs.module_id JOIN public.sec_scope_types st ON st.id=rs.scope_type_id AND st.key='regulator'
    JOIN public.sec_role_scope_values v ON v.role_scope_id=rs.id AND v.value_id IS NOT NULL
   WHERE ur.user_id=_user AND COALESCE(ur.status,'active')='active' AND (ur.effective_from IS NULL OR ur.effective_from<=now()) AND (ur.effective_until IS NULL OR ur.effective_until>=now())
     AND m.key=CASE _area WHEN 'finance' THEN 'fee_management' WHEN 'fit_and_proper' THEN 'fit_and_proper' ELSE 'application_management' END
 ) x $function$;
CREATE OR REPLACE FUNCTION public.notification_regulator_permission_holders(_regulator_id uuid, _module text, _action text)
 RETURNS TABLE(user_id uuid, basis text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
$function$;
CREATE OR REPLACE FUNCTION public.supervisory_plan_activity_set_status(_item_id uuid, _status text, _note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid(); _i public.supervisory_plan_item; _p public.supervisory_plan; _s text := upper(btrim(COALESCE(_status,''))); _stage text;
BEGIN
  IF _uid IS NULL THEN RAISE EXCEPTION 'not_authorized: authentication required' USING ERRCODE='42501'; END IF;
  SELECT * INTO _i FROM public.supervisory_plan_item WHERE id = _item_id FOR UPDATE;
  IF _i.id IS NULL THEN RAISE EXCEPTION 'not_found: planned activity' USING ERRCODE='22023'; END IF;
  SELECT * INTO _p FROM public.supervisory_plan WHERE id = _i.plan_id;
  IF NOT (public.is_super_admin(_uid) OR _i.owner_id = _uid
          OR (public.has_any_permission(_uid, ARRAY['supervisory_spine.edit','prudential_supervision.record_camels_assessment'])
              AND public.supervisory_plan_scope_permits(_uid, _p.entity_ids, _p.regulator_id))) THEN
    RAISE EXCEPTION 'not_authorized: only the assigned officer or a supervisor of this plan can update the activity' USING ERRCODE='42501'; END IF;
  IF _p.status NOT IN ('APPROVED','ACTIVE') THEN
    RAISE EXCEPTION 'plan_not_approved: activities start after the plan is approved' USING ERRCODE='22023'; END IF;
  IF _i.status IN ('COMPLETED','CANCELLED') THEN
    RAISE EXCEPTION 'activity_closed: this activity is already finished' USING ERRCODE='22023'; END IF;
  IF _s NOT IN ('IN_PROGRESS','COMPLETED') THEN RAISE EXCEPTION 'unsupported_status: %', _status USING ERRCODE='22023'; END IF;
  IF _s = 'COMPLETED' THEN
    IF length(btrim(COALESCE(_note,''))) < 10 THEN
      RAISE EXCEPTION 'outcome_required: record the outcome in at least 10 characters' USING ERRCODE='22023'; END IF;
    IF _i.examination_id IS NOT NULL THEN
      SELECT stage INTO _stage FROM public.examinations WHERE id = _i.examination_id;
      IF COALESCE(_stage,'') NOT IN ('closed','cancelled') THEN
        RAISE EXCEPTION 'examination_open: the linked examination is still open (%)', COALESCE(_stage,'no stage') USING ERRCODE='22023'; END IF;
    END IF;
  END IF;
  UPDATE public.supervisory_plan_item SET status = _s, completion_note = CASE WHEN _s='COMPLETED' THEN btrim(_note) ELSE completion_note END,
         completed_at = CASE WHEN _s='COMPLETED' THEN now() ELSE completed_at END,
         completed_by = CASE WHEN _s='COMPLETED' THEN _uid ELSE completed_by END, updated_at = now() WHERE id = _item_id;
  INSERT INTO public.supervisory_plan_event(plan_id, event_type, rationale, detail, actor_id)
  VALUES (_i.plan_id, CASE WHEN _s='COMPLETED' THEN 'ACTIVITY_COMPLETED' ELSE 'ACTIVITY_STARTED' END,
          COALESCE(NULLIF(btrim(COALESCE(_note,'')),''), _i.title), jsonb_build_object('item_id', _i.id, 'from', _i.status, 'to', _s), _uid);
  RETURN jsonb_build_object('id', _item_id, 'status', _s);
END $function$;
CREATE OR REPLACE FUNCTION public.supervisory_plan_change_decide(_change_id uuid, _decision text, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _c public.supervisory_plan_change; _p public.supervisory_plan; _d text := lower(btrim(COALESCE(_decision,'')));
BEGIN
  _uid := public.supervisory_spine_require(ARRAY['supervisory_spine.approve','prudential_supervision.workflow_action']);
  SELECT * INTO _c FROM public.supervisory_plan_change WHERE id = _change_id FOR UPDATE;
  IF _c.id IS NULL THEN RAISE EXCEPTION 'not_found: plan change' USING ERRCODE='22023'; END IF;
  SELECT * INTO _p FROM public.supervisory_plan WHERE id = _c.plan_id;
  IF NOT public.supervisory_plan_scope_permits(_uid, _p.entity_ids, _p.regulator_id) THEN
    RAISE EXCEPTION 'not_authorized: plan outside your supervisory scope' USING ERRCODE='42501'; END IF;
  IF _c.status <> 'PENDING' THEN RAISE EXCEPTION 'change_decided: this change was already decided' USING ERRCODE='22023'; END IF;
  IF _d NOT IN ('approve','reject') THEN RAISE EXCEPTION 'unsupported_decision: %', _decision USING ERRCODE='22023'; END IF;
  IF _c.requested_by = _uid THEN
    RAISE EXCEPTION 'not_authorized: the officer who requested the change cannot decide it' USING ERRCODE='42501'; END IF;
  IF _d = 'reject' AND length(btrim(COALESCE(_reason,''))) < 10 THEN
    RAISE EXCEPTION 'reason_required: give a reason of at least 10 characters' USING ERRCODE='22023'; END IF;
  IF _p.status IN ('COMPLETED','CANCELLED') THEN
    RAISE EXCEPTION 'plan_closed: a % plan cannot be changed', lower(_p.status) USING ERRCODE='22023'; END IF;
  UPDATE public.supervisory_plan_change SET status = CASE WHEN _d='approve' THEN 'APPROVED' ELSE 'REJECTED' END,
         decided_by = _uid, decided_at = now(), decision_reason = NULLIF(btrim(COALESCE(_reason,'')),'') WHERE id = _change_id;
  IF _d = 'approve' THEN PERFORM public.supervisory_plan_change_apply(_change_id, _uid);
  ELSE
    INSERT INTO public.supervisory_plan_event(plan_id, event_type, rationale, detail, actor_id)
    VALUES (_c.plan_id, 'PLAN_CHANGE_REJECTED', btrim(_reason), jsonb_build_object('change_id', _c.id, 'change_type', _c.change_type, 'item_id', _c.item_id), _uid);
  END IF;
  PERFORM public.log_compliance_audit(CASE WHEN _d='approve' THEN 'APPROVE' ELSE 'REJECT' END,'supervisory_plan',_c.plan_id, _c.from_value, _c.to_value,
    'Supervisory plan ' || _p.reference || ': ' || lower(_c.change_type) || ' change ' || CASE WHEN _d='approve' THEN 'approved' ELSE 'rejected' END);
  RETURN jsonb_build_object('id', _change_id, 'status', CASE WHEN _d='approve' THEN 'APPROVED' ELSE 'REJECTED' END);
END $function$;
CREATE OR REPLACE FUNCTION public.supervisory_plan_change_request(_plan_id uuid, _item_id uuid, _change_type text, _new_owner_id uuid DEFAULT NULL::uuid, _new_due_date date DEFAULT NULL::date, _new_scope text DEFAULT NULL::text, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _p public.supervisory_plan; _i public.supervisory_plan_item; _type text := upper(btrim(COALESCE(_change_type,'')));
        _from jsonb; _to jsonb; _id uuid; _direct boolean;
BEGIN
  _uid := public.supervisory_spine_require(ARRAY['supervisory_spine.edit','prudential_supervision.record_camels_assessment']);
  SELECT * INTO _p FROM public.supervisory_plan WHERE id = _plan_id;
  IF _p.id IS NULL THEN RAISE EXCEPTION 'not_found: plan' USING ERRCODE='22023'; END IF;
  IF NOT public.supervisory_plan_scope_permits(_uid, _p.entity_ids, _p.regulator_id) THEN
    RAISE EXCEPTION 'not_authorized: plan outside your supervisory scope' USING ERRCODE='42501'; END IF;
  IF _p.status IN ('COMPLETED','CANCELLED') THEN
    RAISE EXCEPTION 'plan_closed: a % plan cannot be changed', lower(_p.status) USING ERRCODE='22023'; END IF;
  IF _type NOT IN ('REASSIGN','DEFER','SCOPE') THEN
    RAISE EXCEPTION 'unsupported_change: %', _change_type USING ERRCODE='22023'; END IF;
  IF length(btrim(COALESCE(_reason,''))) < 10 THEN
    RAISE EXCEPTION 'reason_required: give a reason of at least 10 characters' USING ERRCODE='22023'; END IF;

  IF _type IN ('REASSIGN','DEFER') THEN
    SELECT * INTO _i FROM public.supervisory_plan_item WHERE id = _item_id AND plan_id = _plan_id;
    IF _i.id IS NULL THEN RAISE EXCEPTION 'not_found: planned activity' USING ERRCODE='22023'; END IF;
    IF _i.status IN ('COMPLETED','CANCELLED') THEN
      RAISE EXCEPTION 'activity_closed: a finished activity cannot be changed' USING ERRCODE='22023'; END IF;
  END IF;
  IF _type = 'REASSIGN' THEN
    IF _new_owner_id IS NULL OR _new_owner_id = _i.owner_id THEN
      RAISE EXCEPTION 'officer_required: choose a different officer' USING ERRCODE='22023'; END IF;
    IF NOT public.supervisory_plan_officer_eligible(_new_owner_id, _i.entity_id) THEN
      RAISE EXCEPTION 'officer_not_eligible: the officer must be a staff member responsible for that institution who can open supervisory plans' USING ERRCODE='22023'; END IF;
    _from := jsonb_build_object('owner_id', _i.owner_id); _to := jsonb_build_object('owner_id', _new_owner_id);
  ELSIF _type = 'DEFER' THEN
    IF _new_due_date IS NULL OR _i.due_date IS NULL OR _new_due_date <= _i.due_date THEN
      RAISE EXCEPTION 'due_date_invalid: the new date must be later than the current due date' USING ERRCODE='22023'; END IF;
    IF _p.target_completion IS NOT NULL AND _new_due_date > _p.target_completion THEN
      RAISE EXCEPTION 'due_date_invalid: the new date must fall inside the plan period' USING ERRCODE='22023'; END IF;
    _from := jsonb_build_object('due_date', _i.due_date); _to := jsonb_build_object('due_date', _new_due_date);
  ELSE
    IF length(btrim(COALESCE(_new_scope,''))) < 10 OR btrim(_new_scope) = btrim(COALESCE(_p.scope,'')) THEN
      RAISE EXCEPTION 'scope_required: describe the amended scope (at least 10 characters, different from the current scope)' USING ERRCODE='22023'; END IF;
    _item_id := NULL;
    _from := jsonb_build_object('scope', _p.scope); _to := jsonb_build_object('scope', btrim(_new_scope));
  END IF;
  IF EXISTS (SELECT 1 FROM public.supervisory_plan_change c WHERE c.plan_id = _plan_id AND c.status = 'PENDING'
              AND c.change_type = _type AND c.item_id IS NOT DISTINCT FROM _item_id) THEN
    RAISE EXCEPTION 'change_pending: the same change is already waiting for approval' USING ERRCODE='22023'; END IF;

  _direct := _p.status = 'DRAFT';
  INSERT INTO public.supervisory_plan_change(plan_id, item_id, change_type, from_value, to_value, reason, status, requested_by,
                                             decided_by, decided_at, decision_reason)
  VALUES (_plan_id, _item_id, _type, _from, _to, btrim(_reason), CASE WHEN _direct THEN 'APPROVED' ELSE 'PENDING' END, _uid,
          CASE WHEN _direct THEN _uid END, CASE WHEN _direct THEN now() END,
          CASE WHEN _direct THEN 'Draft plan: change applied by the preparer before submission.' END)
  RETURNING id INTO _id;
  INSERT INTO public.supervisory_plan_event(plan_id, event_type, rationale, detail, actor_id)
  VALUES (_plan_id, 'PLAN_CHANGE_REQUESTED', btrim(_reason),
          jsonb_build_object('change_id', _id, 'change_type', _type, 'item_id', _item_id, 'from', _from, 'to', _to), _uid);
  IF _direct THEN PERFORM public.supervisory_plan_change_apply(_id, _uid); END IF;
  PERFORM public.log_compliance_audit('UPDATE','supervisory_plan',_plan_id, _from, _to,
    'Supervisory plan ' || _p.reference || ': ' || lower(_type) || ' change ' || CASE WHEN _direct THEN 'applied' ELSE 'requested' END);
  RETURN jsonb_build_object('id', _id, 'status', CASE WHEN _direct THEN 'APPROVED' ELSE 'PENDING' END);
END $function$;
CREATE OR REPLACE FUNCTION public.examination_create_from_plan(_item_id uuid, _payload jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _i public.supervisory_plan_item; _p public.supervisory_plan; _name text; _r jsonb; _id uuid; _lead uuid;
BEGIN
  _uid := public.conduct_require('prudential_supervision','manage_examination');
  SELECT * INTO _i FROM public.supervisory_plan_item WHERE id = _item_id FOR UPDATE;
  IF _i.id IS NULL THEN RAISE EXCEPTION 'not_found: planned activity' USING ERRCODE='22023'; END IF;
  SELECT * INTO _p FROM public.supervisory_plan WHERE id = _i.plan_id;
  IF NOT public.supervisory_plan_scope_permits(_uid, _p.entity_ids, _p.regulator_id) THEN
    RAISE EXCEPTION 'not_authorized: plan outside your supervisory scope' USING ERRCODE='42501'; END IF;
  IF upper(COALESCE(_p.domain_code,'PRUDENTIAL')) <> 'PRUDENTIAL' THEN
    RAISE EXCEPTION 'unsupported_plan: only prudential plans open examinations here' USING ERRCODE='22023'; END IF;
  IF _p.status NOT IN ('APPROVED','ACTIVE') THEN
    RAISE EXCEPTION 'plan_not_approved: the plan must be approved before an examination is opened from it' USING ERRCODE='22023'; END IF;
  IF _i.entity_id IS NULL OR _i.engagement_type IS NULL THEN
    RAISE EXCEPTION 'activity_not_examinable: this activity names no institution or activity type' USING ERRCODE='22023'; END IF;
  IF _i.examination_id IS NOT NULL THEN
    RAISE EXCEPTION 'examination_already_opened: this activity already has an examination' USING ERRCODE='22023'; END IF;
  IF _i.status IN ('COMPLETED','CANCELLED') THEN
    RAISE EXCEPTION 'activity_closed: this activity is completed or cancelled' USING ERRCODE='22023'; END IF;
  _lead := NULLIF(_payload->>'lead_examiner_id','')::uuid;
  IF _lead IS NULL THEN RAISE EXCEPTION 'lead_examiner_required: choose the lead examiner' USING ERRCODE='22023'; END IF;
  SELECT name INTO _name FROM public.licensees WHERE id = _i.entity_id;
  _r := public.examination_create(jsonb_build_object(
          'entity_id', _i.entity_id, 'engagement_type', _i.engagement_type,
          'title', COALESCE(NULLIF(btrim(_payload->>'title'),''), _name || ' - ' || COALESCE(_p.period_label,'') || ' planned examination'),
          'lead_examiner_id', _lead,
          'period_under_review_start', _payload->>'period_under_review_start', 'period_under_review_end', _payload->>'period_under_review_end',
          'fieldwork_start', _payload->>'fieldwork_start', 'fieldwork_end', _payload->>'fieldwork_end'));
  _id := (_r->>'id')::uuid;
  UPDATE public.examinations SET plan_id = _p.id, plan_item_id = _i.id, domain_code = COALESCE(domain_code, 'PRUDENTIAL') WHERE id = _id;
  UPDATE public.supervisory_plan_item SET examination_id = _id, status = 'IN_PROGRESS', updated_at = now() WHERE id = _i.id;
  INSERT INTO public.supervisory_plan_event(plan_id, event_type, rationale, detail, actor_id)
  VALUES (_p.id, 'EXAMINATION_OPENED', 'Examination ' || COALESCE(_r->>'reference','') || ' opened for ' || COALESCE(_name,'the institution') || '.',
          jsonb_build_object('item_id', _i.id, 'examination_id', _id, 'reference', _r->>'reference', 'lead_examiner_id', _lead), _uid);
  INSERT INTO public.examination_events(examination_id, event_type, actor_id, notes, metadata)
  VALUES (_id, 'opened_from_plan', _uid, 'Opened from supervisory plan ' || COALESCE(_p.reference,''),
          jsonb_build_object('plan_id', _p.id, 'plan_reference', _p.reference, 'plan_item_id', _i.id));
  PERFORM public.create_notification(_lead, 'Examination assigned',
    'You are lead examiner of ' || COALESCE(_r->>'reference','an examination') || ' (' || COALESCE(_name,'') || '), opened from plan ' || COALESCE(_p.reference,'') || '.',
    'info', 'examination', _id::text);
  RETURN jsonb_build_object('id', _id, 'reference', _r->>'reference', 'plan_id', _p.id);
END $function$;
CREATE OR REPLACE FUNCTION public.correspondence_staff_thread_ids(_user uuid)
 RETURNS uuid[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 WITH e AS (SELECT public.institution_scope_ids(_user) ids, public.institution_staff_regulators(_user) regs)
 SELECT COALESCE(array_agg(t.id),'{}'::uuid[]) FROM public.correspondence_threads t, e WHERE _user IS NOT NULL AND (
   t.assigned_officer_id=_user OR t.created_by=_user OR EXISTS(SELECT 1 FROM public.correspondence_thread_participants p WHERE p.thread_id=t.id AND p.user_id=_user AND p.is_internal)
   OR CASE WHEN t.licensee_id IS NOT NULL THEN t.licensee_id=ANY(e.ids)
           WHEN lower(COALESCE(t.source_type,'')) IN ('application','applications') AND t.source_id IS NOT NULL THEN true -- the application rule on this table decides
           WHEN t.regulator_id IS NOT NULL THEN t.regulator_id=ANY(e.regs) ELSE COALESCE(public.is_internal_staff(t.created_by) AND public.institution_staff_regulators(t.created_by) && e.regs, false) END) $function$;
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
               AND public.document_staff_right(auth.uid(), COALESCE(NULLIF(g.entity_type,''), CASE WHEN g.primary_entity_id IS NOT NULL THEN 'institution' END), g.entity_id::text)
               AND (COALESCE(g.confidentiality_classification,'entity') IN ('public','entity')
                    OR (g.confidentiality_classification = 'regulator_internal' AND public.dms_has('view_internal'))
                    OR (g.confidentiality_classification IN ('restricted','confidential','legal_privileged')
                        AND public.dms_has('view_restricted')))
               -- Institution scope: inside the officer's institutions, or (no institution yet / whole
               -- register) only with the document right meant for that.
               AND CASE
                     WHEN g.primary_entity_id IS NOT NULL THEN public.can_read_licensee(auth.uid(), g.primary_entity_id)
                       AND (lower(COALESCE(g.source_module,'')) LIKE 'aml%' OR public.institution_in_scope(auth.uid(), g.primary_entity_id, 'case'))
                     -- No institution recorded: the record the document is filed on decides; an unknown record opens nothing.
                     WHEN NULLIF(btrim(COALESCE(g.entity_id::text,'')),'') IS NOT NULL THEN public.staff_record_in_scope(auth.uid(), g.entity_type, g.entity_id::text)
                     ELSE public.dms_has('view') OR public.dms_has('bulk_manage') END)
           OR (g.primary_entity_id IS NOT NULL
               AND NOT public.is_doc_staff(auth.uid())
               AND COALESCE(g.confidentiality_classification,'entity') IN ('public','entity')
               AND public.can_current_user_access_licensee(g.primary_entity_id, NULL))
       END);
$function$;
CREATE OR REPLACE FUNCTION public.e360_section_in_scope(_user uuid, _entity uuid, _section text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 SELECT public.e360_section_allowed(_user,_section) AND (_section LIKE 'aml%' OR CASE
   WHEN _section IN ('overview','identity','business_profile','licences','ownership','relationships','governance','timeline','provenance') THEN public.institution_in_scope(_user,_entity,'record')
   ELSE public.institution_in_scope(_user,_entity,'case') OR public.module_entity_in_scope(_user,_entity,ARRAY[CASE
      WHEN _section LIKE 'fit_and_proper%' THEN 'fit_and_proper' WHEN _section IN ('prudential','risk','supervision') THEN 'prudential_supervision'
      WHEN _section='returns' THEN 'returns_management' WHEN _section='examinations' THEN 'inspection_management'
      WHEN _section='enforcement' THEN 'enforcement_management' WHEN _section='market_conduct' THEN 'market_conduct' ELSE 'none' END]) END) $function$;
CREATE OR REPLACE FUNCTION public.tg_correspondence_scope_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
 IF auth.uid() IS NULL THEN RETURN NEW; END IF;
 IF TG_OP='INSERT' THEN
  IF NEW.licensee_id IS NOT NULL AND public.is_internal_staff(auth.uid()) AND NOT public.institution_in_scope(auth.uid(),NEW.licensee_id,'case') THEN
   RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
  RETURN NEW;
 END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_in_scope(auth.uid(),OLD.id,true) THEN
  RAISE EXCEPTION 'This conversation belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_can_work(auth.uid(),OLD.id) THEN
  RAISE EXCEPTION 'Your access to conversations is read only.' USING ERRCODE='42501'; END IF;
 IF NEW.assigned_officer_id IS NOT NULL AND NEW.assigned_officer_id IS DISTINCT FROM OLD.assigned_officer_id
    AND NOT public.correspondence_staff_in_scope(NEW.assigned_officer_id,OLD.id,false) THEN
  RAISE EXCEPTION 'The chosen officer is not authorised for this institution. Choose an officer of its regulator.' USING ERRCODE='42501'; END IF;
 IF NEW.licensee_id IS NOT NULL AND NEW.licensee_id IS DISTINCT FROM OLD.licensee_id AND public.is_internal_staff(auth.uid())
    AND NOT public.institution_in_scope(auth.uid(),NEW.licensee_id,'case') THEN
  RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 RETURN NEW;
END $function$;
CREATE OR REPLACE FUNCTION public.correspondence_staff_in_scope(_user uuid, _thread uuid, _personal boolean DEFAULT true)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 SELECT _user IS NOT NULL AND EXISTS(SELECT 1 FROM public.correspondence_threads t WHERE t.id=_thread AND (
   public.is_super_admin(_user)
   OR (_personal AND (t.assigned_officer_id=_user OR t.created_by=_user OR EXISTS(SELECT 1 FROM public.correspondence_thread_participants p WHERE p.thread_id=t.id AND p.user_id=_user AND p.is_internal)))
   OR CASE WHEN t.licensee_id IS NOT NULL THEN public.institution_in_scope(_user,t.licensee_id,'case')
           WHEN lower(COALESCE(t.source_type,'')) IN ('application','applications') AND t.source_id IS NOT NULL THEN EXISTS(SELECT 1 FROM public.applications ap WHERE ap.id=t.source_id) AND public.application_within_responsibility(_user,t.source_id)
           WHEN t.regulator_id IS NOT NULL THEN t.regulator_id=ANY(public.institution_staff_regulators(_user))
           ELSE COALESCE(public.is_internal_staff(t.created_by) AND public.institution_staff_regulators(t.created_by) && public.institution_staff_regulators(_user), false) END)) $function$;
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
  IF NOT public.e360_section_in_scope(u,_entity_id,_section) THEN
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
DO $check$ BEGIN IF EXISTS(SELECT 1 FROM (VALUES ('address_projection_queue',0,'820ce97b84cef7a3072f13b7097334ec'),('fee_assessment_ensure',2,'7ed04a523484ee44f5ab8e0bfd67fc4a'),('assign_primary_user',2,'3507380c2f0aac51d6c6e4caab6c316e'),('complaint_duplicate_decision_allowed',2,'427a6dc6b134d7ede5fe158c3759544c'),('enforcement_publication_action',3,'cf553a8dc721213d149ee16cc60276f8'),('entity_access_request_authority',3,'c6d0eabb01667c815681bd47ac1cc6ab'),('entity_primary_user_status',1,'d9b9a243d988ca38a5a5f0e14fb7eb68'),('fee_assessment_overview',1,'893c4377160e0f4ef59722ec0e3ddbfe'),('fee_can_administer_regulator',2,'3c1afdb4e38934637e62d2efa087b6c6'),('fee_collected_in_reporting_currency',1,'31f10050fb5426168d3e79f76f49f24a'),('fee_reconciliation_in_scope',3,'77533d3fbfd521cb98a63d11c0f5be50'),('fee_reconciliation_ingest',3,'930741872f9b876e68a9d3048c76faed'),('fee_refund_can_read',1,'4e4468db535acba0a1c5092633fbad7e'),('fee_waiver_can_read',1,'05ddcc116076aac1b4d604a98147f141'),('finalize_complaint_with_attachments',2,'9359102fbf7819568974dfcf92cd4900'),('fp_my_regulators',0,'24ed606b62167f9990f1c7e3e0c3287e'),('fp_caller_reads_any',1,'b2713c3e585331c322fbf85b9b85946a'),('fp_committee_create',5,'ea1ebe9e49575c364c61a1442cc0a562'),('fp_committee_readable',2,'0088fe00ed1f50df91caf3834c11d5ac'),('fp_stamp_regulator',0,'58ddb070e483cda9e177db78f98a1a52'),('sec_profile_regulator_edit_allowed',3,'1b71114ab06ad0e34a7b2a72435e10be'),('payment_state',1,'758d350d384d7d2e20be1939f68676f3'),('sec_actor_covers_regulators',2,'8a7a8357cfa2f3ef09de65a247a855fa'),('sec_actor_covers_entity',2,'d5815c202f633708c20430c20a57e803'),('sec_staff_portfolio_guard',0,'2826bbf4f114d0ad05192255c174a045'),('thematic_review_in_scope',2,'05c44b6f8c6c089194095b5205ce85ae'),('thematic_review_scope_guard',0,'f8e9ffeb447658a76eb60c1180d81ad9'),('fp_staff_covers',3,'f91139266c4d95faf580faa370798979'),('fp_regulator_visible',1,'9820df736ed440a213a77b2b16f0d2a4'),('complaint_read_within_portfolio',3,'6032efbf89baf2ff453b07a448b4891a'),('payment_finance_can_read',2,'069d0c602bb8c903db8b4efd64e1bd2a'),('fee_arrears_report',2,'02251dc14d65f3fa22b09762f47d0356'),('fee_totals_by_currency',1,'1014a14a3859b9c138f9025d78241cd5'),('payment_finance_decide',3,'746db7832328c0939231f0d36fc278a3'),('staff_application_regulators',2,'deba340bea25e9de5f6561afd5e9770f'),('notification_regulator_permission_holders',3,'eca6864659706348176c49280cf71253'),('supervisory_plan_activity_set_status',3,'f55ab1f972a05fbc472788266dd86fa0'),('supervisory_plan_change_decide',3,'f5d893435684584da2320f3838e49b22'),('supervisory_plan_change_request',7,'37f0ae68c725527576e9e87fbc89bb30'),('examination_create_from_plan',2,'165246efdadff131486fee5d00d7917b'),('correspondence_staff_thread_ids',1,'eae42be8bc7cbf43ce9ba00a4864fc73'),('dms_can_view_document',1,'c1318576fa1b66a9539ff52145c1660c'),('e360_section_in_scope',3,'55de6e8f4e3f6fa479b91e802efaa569'),('tg_correspondence_scope_guard',0,'a662253c718adaa73d00f326f393b771'),('correspondence_staff_in_scope',3,'022987ac7a82ca2e91726e44d7347404'),('entity360_section',5,'878e9c72bdc186464d44bcfbaa895a83')) e(n,a,h) LEFT JOIN pg_proc p ON p.proname=e.n AND p.pronargs=e.a AND p.pronamespace='public'::regnamespace WHERE p.oid IS NULL OR md5(pg_get_functiondef(p.oid))<>e.h) THEN RAISE EXCEPTION 'rollback routine mismatch'; END IF; RAISE NOTICE 'PASS rollback restores 46 original routine definitions exactly'; END $check$;
DO $preserve$ BEGIN
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM applications t)<>'7f8a8b1b2257eb1bb4cd543c863ac8d9' THEN RAISE EXCEPTION 'data changed: applications'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM licenses t)<>'2c0fbf780dca5d48f93ccbf846c07720' THEN RAISE EXCEPTION 'data changed: licenses'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM profiles t)<>'199ca310e3e52b0fa49621a29c921283' THEN RAISE EXCEPTION 'data changed: profiles'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM staff_portfolios t)<>'25e2712b6247aeeb01f414f9fdfa5fd4' THEN RAISE EXCEPTION 'data changed: staff_portfolios'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM staff_portfolio_scopes t)<>'7f885e76c950ddfb761ba84b5633dcba' THEN RAISE EXCEPTION 'data changed: staff_portfolio_scopes'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM sec_roles t)<>'87afeb4a98c6375abddcbb493f100c3b' THEN RAISE EXCEPTION 'data changed: sec_roles'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY user_id,role_id),'empty')) FROM sec_user_roles t)<>'d54bb2a25e0286cd52d23a3d357b8845' THEN RAISE EXCEPTION 'data changed: sec_user_roles'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM regulators t)<>'c11d9f2c1e4ee244a327d61e5fca92e0' THEN RAISE EXCEPTION 'data changed: regulators'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM sectors t)<>'6ce8b6c79df06f5dac49bf099f5cc6a2' THEN RAISE EXCEPTION 'data changed: sectors'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM approval_steps t)<>'cf339e6ea8bc73d5cfa30cbf6dfbff96' THEN RAISE EXCEPTION 'data changed: approval_steps'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY created_at),'empty')) FROM drizzle.__drizzle_migrations t)<>'52addafd66da4a282c742fb256b48aba' THEN RAISE EXCEPTION 'data changed: drizzle.__drizzle_migrations'; END IF;
RAISE NOTICE 'PASS fingerprints unchanged for 11 record/configuration/permission/history populations'; END $preserve$;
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

REVOKE ALL ON FUNCTION public.sec_user_regulators(uuid,text[]), public.sec_actor_covers_regulators(uuid,uuid[],text[]), public.sec_actor_covers_entity(uuid,uuid,text[]) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.sec_user_regulators(uuid,text[]), public.sec_actor_covers_regulators(uuid,uuid[],text[]), public.sec_actor_covers_entity(uuid,uuid,text[]) TO service_role;
CREATE OR REPLACE FUNCTION public.correspondence_staff_in_scope(_user uuid,_thread uuid,_personal boolean DEFAULT true)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT _user IS NOT NULL AND EXISTS(SELECT 1 FROM public.correspondence_threads t WHERE t.id=_thread AND (
 public.is_super_admin(_user)
 OR (_personal AND (t.assigned_officer_id=_user OR t.created_by=_user OR EXISTS(SELECT 1 FROM public.correspondence_thread_participants p WHERE p.thread_id=t.id AND p.user_id=_user AND p.is_internal)))
 OR CASE
 WHEN lower(COALESCE(t.source_type,'')) LIKE 'aml%' THEN CASE WHEN t.licensee_id IS NOT NULL THEN public.institution_in_scope(_user,t.licensee_id,'case') WHEN t.regulator_id IS NOT NULL THEN t.regulator_id=ANY(public.institution_staff_regulators(_user)) ELSE COALESCE(public.is_internal_staff(t.created_by) AND public.institution_staff_regulators(t.created_by) && public.institution_staff_regulators(_user),false) END
 WHEN lower(COALESCE(t.source_type,'')) IN ('application','applications') AND t.source_id IS NOT NULL THEN EXISTS(SELECT 1 FROM public.applications ap WHERE ap.id=t.source_id) AND public.application_within_responsibility(_user,t.source_id)
 WHEN t.source_id IS NOT NULL AND NULLIF(t.source_type,'') IS NOT NULL THEN public.staff_record_in_scope(_user,t.source_type,t.source_id::text)
 WHEN t.licensee_id IS NOT NULL THEN public.module_entity_in_scope(_user,t.licensee_id,ARRAY['correspondence_management'])
 WHEN t.regulator_id IS NOT NULL THEN t.regulator_id=ANY(public.sec_user_regulators(_user,ARRAY['correspondence_management']))
 ELSE COALESCE(public.is_internal_staff(t.created_by) AND public.sec_user_regulators(t.created_by,ARRAY['correspondence_management']) && public.sec_user_regulators(_user,ARRAY['correspondence_management']),false) END));
$$;
CREATE OR REPLACE FUNCTION public.supervisory_plan_scope_permits(_uid uuid,_entity_ids uuid[],_regulator_id uuid,_domain text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT CASE WHEN upper(COALESCE(_domain,'PRUDENTIAL')) IN ('AML_CFT','AML') THEN public.supervisory_plan_scope_permits(_uid,_entity_ids,_regulator_id)
 ELSE public.supervision_record_in_scope(_uid,_entity_ids,_regulator_id,NULL::uuid,_domain) END;
$$;
REVOKE ALL ON FUNCTION public.supervisory_plan_scope_permits(uuid,uuid[],uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.supervisory_plan_scope_permits(uuid,uuid[],uuid,text) TO authenticated,service_role;
CREATE OR REPLACE FUNCTION public.supervisory_plan_activity_set_status(_item_id uuid, _status text, _note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid(); _i public.supervisory_plan_item; _p public.supervisory_plan; _s text := upper(btrim(COALESCE(_status,''))); _stage text;
BEGIN
  IF _uid IS NULL THEN RAISE EXCEPTION 'not_authorized: authentication required' USING ERRCODE='42501'; END IF;
  SELECT * INTO _i FROM public.supervisory_plan_item WHERE id = _item_id FOR UPDATE;
  IF _i.id IS NULL THEN RAISE EXCEPTION 'not_found: planned activity' USING ERRCODE='22023'; END IF;
  SELECT * INTO _p FROM public.supervisory_plan WHERE id = _i.plan_id;
  IF NOT (public.is_super_admin(_uid) OR _i.owner_id = _uid
          OR (public.has_any_permission(_uid, ARRAY['supervisory_spine.edit','prudential_supervision.record_camels_assessment'])
              AND public.supervisory_plan_scope_permits(_uid, _p.entity_ids, _p.regulator_id, _p.domain_code))) THEN
    RAISE EXCEPTION 'not_authorized: only the assigned officer or a supervisor of this plan can update the activity' USING ERRCODE='42501'; END IF;
  IF _p.status NOT IN ('APPROVED','ACTIVE') THEN
    RAISE EXCEPTION 'plan_not_approved: activities start after the plan is approved' USING ERRCODE='22023'; END IF;
  IF _i.status IN ('COMPLETED','CANCELLED') THEN
    RAISE EXCEPTION 'activity_closed: this activity is already finished' USING ERRCODE='22023'; END IF;
  IF _s NOT IN ('IN_PROGRESS','COMPLETED') THEN RAISE EXCEPTION 'unsupported_status: %', _status USING ERRCODE='22023'; END IF;
  IF _s = 'COMPLETED' THEN
    IF length(btrim(COALESCE(_note,''))) < 10 THEN
      RAISE EXCEPTION 'outcome_required: record the outcome in at least 10 characters' USING ERRCODE='22023'; END IF;
    IF _i.examination_id IS NOT NULL THEN
      SELECT stage INTO _stage FROM public.examinations WHERE id = _i.examination_id;
      IF COALESCE(_stage,'') NOT IN ('closed','cancelled') THEN
        RAISE EXCEPTION 'examination_open: the linked examination is still open (%)', COALESCE(_stage,'no stage') USING ERRCODE='22023'; END IF;
    END IF;
  END IF;
  UPDATE public.supervisory_plan_item SET status = _s, completion_note = CASE WHEN _s='COMPLETED' THEN btrim(_note) ELSE completion_note END,
         completed_at = CASE WHEN _s='COMPLETED' THEN now() ELSE completed_at END,
         completed_by = CASE WHEN _s='COMPLETED' THEN _uid ELSE completed_by END, updated_at = now() WHERE id = _item_id;
  INSERT INTO public.supervisory_plan_event(plan_id, event_type, rationale, detail, actor_id)
  VALUES (_i.plan_id, CASE WHEN _s='COMPLETED' THEN 'ACTIVITY_COMPLETED' ELSE 'ACTIVITY_STARTED' END,
          COALESCE(NULLIF(btrim(COALESCE(_note,'')),''), _i.title), jsonb_build_object('item_id', _i.id, 'from', _i.status, 'to', _s), _uid);
  RETURN jsonb_build_object('id', _item_id, 'status', _s);
END $function$;
CREATE OR REPLACE FUNCTION public.supervisory_plan_change_decide(_change_id uuid, _decision text, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _c public.supervisory_plan_change; _p public.supervisory_plan; _d text := lower(btrim(COALESCE(_decision,'')));
BEGIN
  _uid := public.supervisory_spine_require(ARRAY['supervisory_spine.approve','prudential_supervision.workflow_action']);
  SELECT * INTO _c FROM public.supervisory_plan_change WHERE id = _change_id FOR UPDATE;
  IF _c.id IS NULL THEN RAISE EXCEPTION 'not_found: plan change' USING ERRCODE='22023'; END IF;
  SELECT * INTO _p FROM public.supervisory_plan WHERE id = _c.plan_id;
  IF NOT public.supervisory_plan_scope_permits(_uid, _p.entity_ids, _p.regulator_id, _p.domain_code) THEN
    RAISE EXCEPTION 'not_authorized: plan outside your supervisory scope' USING ERRCODE='42501'; END IF;
  IF _c.status <> 'PENDING' THEN RAISE EXCEPTION 'change_decided: this change was already decided' USING ERRCODE='22023'; END IF;
  IF _d NOT IN ('approve','reject') THEN RAISE EXCEPTION 'unsupported_decision: %', _decision USING ERRCODE='22023'; END IF;
  IF _c.requested_by = _uid THEN
    RAISE EXCEPTION 'not_authorized: the officer who requested the change cannot decide it' USING ERRCODE='42501'; END IF;
  IF _d = 'reject' AND length(btrim(COALESCE(_reason,''))) < 10 THEN
    RAISE EXCEPTION 'reason_required: give a reason of at least 10 characters' USING ERRCODE='22023'; END IF;
  IF _p.status IN ('COMPLETED','CANCELLED') THEN
    RAISE EXCEPTION 'plan_closed: a % plan cannot be changed', lower(_p.status) USING ERRCODE='22023'; END IF;
  UPDATE public.supervisory_plan_change SET status = CASE WHEN _d='approve' THEN 'APPROVED' ELSE 'REJECTED' END,
         decided_by = _uid, decided_at = now(), decision_reason = NULLIF(btrim(COALESCE(_reason,'')),'') WHERE id = _change_id;
  IF _d = 'approve' THEN PERFORM public.supervisory_plan_change_apply(_change_id, _uid);
  ELSE
    INSERT INTO public.supervisory_plan_event(plan_id, event_type, rationale, detail, actor_id)
    VALUES (_c.plan_id, 'PLAN_CHANGE_REJECTED', btrim(_reason), jsonb_build_object('change_id', _c.id, 'change_type', _c.change_type, 'item_id', _c.item_id), _uid);
  END IF;
  PERFORM public.log_compliance_audit(CASE WHEN _d='approve' THEN 'APPROVE' ELSE 'REJECT' END,'supervisory_plan',_c.plan_id, _c.from_value, _c.to_value,
    'Supervisory plan ' || _p.reference || ': ' || lower(_c.change_type) || ' change ' || CASE WHEN _d='approve' THEN 'approved' ELSE 'rejected' END);
  RETURN jsonb_build_object('id', _change_id, 'status', CASE WHEN _d='approve' THEN 'APPROVED' ELSE 'REJECTED' END);
END $function$;
CREATE OR REPLACE FUNCTION public.supervisory_plan_change_request(_plan_id uuid, _item_id uuid, _change_type text, _new_owner_id uuid DEFAULT NULL::uuid, _new_due_date date DEFAULT NULL::date, _new_scope text DEFAULT NULL::text, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _p public.supervisory_plan; _i public.supervisory_plan_item; _type text := upper(btrim(COALESCE(_change_type,'')));
        _from jsonb; _to jsonb; _id uuid; _direct boolean;
BEGIN
  _uid := public.supervisory_spine_require(ARRAY['supervisory_spine.edit','prudential_supervision.record_camels_assessment']);
  SELECT * INTO _p FROM public.supervisory_plan WHERE id = _plan_id;
  IF _p.id IS NULL THEN RAISE EXCEPTION 'not_found: plan' USING ERRCODE='22023'; END IF;
  IF NOT public.supervisory_plan_scope_permits(_uid, _p.entity_ids, _p.regulator_id, _p.domain_code) THEN
    RAISE EXCEPTION 'not_authorized: plan outside your supervisory scope' USING ERRCODE='42501'; END IF;
  IF _p.status IN ('COMPLETED','CANCELLED') THEN
    RAISE EXCEPTION 'plan_closed: a % plan cannot be changed', lower(_p.status) USING ERRCODE='22023'; END IF;
  IF _type NOT IN ('REASSIGN','DEFER','SCOPE') THEN
    RAISE EXCEPTION 'unsupported_change: %', _change_type USING ERRCODE='22023'; END IF;
  IF length(btrim(COALESCE(_reason,''))) < 10 THEN
    RAISE EXCEPTION 'reason_required: give a reason of at least 10 characters' USING ERRCODE='22023'; END IF;

  IF _type IN ('REASSIGN','DEFER') THEN
    SELECT * INTO _i FROM public.supervisory_plan_item WHERE id = _item_id AND plan_id = _plan_id;
    IF _i.id IS NULL THEN RAISE EXCEPTION 'not_found: planned activity' USING ERRCODE='22023'; END IF;
    IF _i.status IN ('COMPLETED','CANCELLED') THEN
      RAISE EXCEPTION 'activity_closed: a finished activity cannot be changed' USING ERRCODE='22023'; END IF;
  END IF;
  IF _type = 'REASSIGN' THEN
    IF _new_owner_id IS NULL OR _new_owner_id = _i.owner_id THEN
      RAISE EXCEPTION 'officer_required: choose a different officer' USING ERRCODE='22023'; END IF;
    IF NOT public.supervisory_plan_officer_eligible(_new_owner_id, _i.entity_id) THEN
      RAISE EXCEPTION 'officer_not_eligible: the officer must be a staff member responsible for that institution who can open supervisory plans' USING ERRCODE='22023'; END IF;
    _from := jsonb_build_object('owner_id', _i.owner_id); _to := jsonb_build_object('owner_id', _new_owner_id);
  ELSIF _type = 'DEFER' THEN
    IF _new_due_date IS NULL OR _i.due_date IS NULL OR _new_due_date <= _i.due_date THEN
      RAISE EXCEPTION 'due_date_invalid: the new date must be later than the current due date' USING ERRCODE='22023'; END IF;
    IF _p.target_completion IS NOT NULL AND _new_due_date > _p.target_completion THEN
      RAISE EXCEPTION 'due_date_invalid: the new date must fall inside the plan period' USING ERRCODE='22023'; END IF;
    _from := jsonb_build_object('due_date', _i.due_date); _to := jsonb_build_object('due_date', _new_due_date);
  ELSE
    IF length(btrim(COALESCE(_new_scope,''))) < 10 OR btrim(_new_scope) = btrim(COALESCE(_p.scope,'')) THEN
      RAISE EXCEPTION 'scope_required: describe the amended scope (at least 10 characters, different from the current scope)' USING ERRCODE='22023'; END IF;
    _item_id := NULL;
    _from := jsonb_build_object('scope', _p.scope); _to := jsonb_build_object('scope', btrim(_new_scope));
  END IF;
  IF EXISTS (SELECT 1 FROM public.supervisory_plan_change c WHERE c.plan_id = _plan_id AND c.status = 'PENDING'
              AND c.change_type = _type AND c.item_id IS NOT DISTINCT FROM _item_id) THEN
    RAISE EXCEPTION 'change_pending: the same change is already waiting for approval' USING ERRCODE='22023'; END IF;

  _direct := _p.status = 'DRAFT';
  INSERT INTO public.supervisory_plan_change(plan_id, item_id, change_type, from_value, to_value, reason, status, requested_by,
                                             decided_by, decided_at, decision_reason)
  VALUES (_plan_id, _item_id, _type, _from, _to, btrim(_reason), CASE WHEN _direct THEN 'APPROVED' ELSE 'PENDING' END, _uid,
          CASE WHEN _direct THEN _uid END, CASE WHEN _direct THEN now() END,
          CASE WHEN _direct THEN 'Draft plan: change applied by the preparer before submission.' END)
  RETURNING id INTO _id;
  INSERT INTO public.supervisory_plan_event(plan_id, event_type, rationale, detail, actor_id)
  VALUES (_plan_id, 'PLAN_CHANGE_REQUESTED', btrim(_reason),
          jsonb_build_object('change_id', _id, 'change_type', _type, 'item_id', _item_id, 'from', _from, 'to', _to), _uid);
  IF _direct THEN PERFORM public.supervisory_plan_change_apply(_id, _uid); END IF;
  PERFORM public.log_compliance_audit('UPDATE','supervisory_plan',_plan_id, _from, _to,
    'Supervisory plan ' || _p.reference || ': ' || lower(_type) || ' change ' || CASE WHEN _direct THEN 'applied' ELSE 'requested' END);
  RETURN jsonb_build_object('id', _id, 'status', CASE WHEN _direct THEN 'APPROVED' ELSE 'PENDING' END);
END $function$;
CREATE OR REPLACE FUNCTION public.examination_create_from_plan(_item_id uuid, _payload jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _i public.supervisory_plan_item; _p public.supervisory_plan; _name text; _r jsonb; _id uuid; _lead uuid;
BEGIN
  _uid := public.conduct_require('prudential_supervision','manage_examination');
  SELECT * INTO _i FROM public.supervisory_plan_item WHERE id = _item_id FOR UPDATE;
  IF _i.id IS NULL THEN RAISE EXCEPTION 'not_found: planned activity' USING ERRCODE='22023'; END IF;
  SELECT * INTO _p FROM public.supervisory_plan WHERE id = _i.plan_id;
  IF NOT public.supervisory_plan_scope_permits(_uid, _p.entity_ids, _p.regulator_id, _p.domain_code) THEN
    RAISE EXCEPTION 'not_authorized: plan outside your supervisory scope' USING ERRCODE='42501'; END IF;
  IF upper(COALESCE(_p.domain_code,'PRUDENTIAL')) <> 'PRUDENTIAL' THEN
    RAISE EXCEPTION 'unsupported_plan: only prudential plans open examinations here' USING ERRCODE='22023'; END IF;
  IF _p.status NOT IN ('APPROVED','ACTIVE') THEN
    RAISE EXCEPTION 'plan_not_approved: the plan must be approved before an examination is opened from it' USING ERRCODE='22023'; END IF;
  IF _i.entity_id IS NULL OR _i.engagement_type IS NULL THEN
    RAISE EXCEPTION 'activity_not_examinable: this activity names no institution or activity type' USING ERRCODE='22023'; END IF;
  IF _i.examination_id IS NOT NULL THEN
    RAISE EXCEPTION 'examination_already_opened: this activity already has an examination' USING ERRCODE='22023'; END IF;
  IF _i.status IN ('COMPLETED','CANCELLED') THEN
    RAISE EXCEPTION 'activity_closed: this activity is completed or cancelled' USING ERRCODE='22023'; END IF;
  _lead := NULLIF(_payload->>'lead_examiner_id','')::uuid;
  IF _lead IS NULL THEN RAISE EXCEPTION 'lead_examiner_required: choose the lead examiner' USING ERRCODE='22023'; END IF;
  SELECT name INTO _name FROM public.licensees WHERE id = _i.entity_id;
  _r := public.examination_create(jsonb_build_object(
          'entity_id', _i.entity_id, 'engagement_type', _i.engagement_type,
          'title', COALESCE(NULLIF(btrim(_payload->>'title'),''), _name || ' - ' || COALESCE(_p.period_label,'') || ' planned examination'),
          'lead_examiner_id', _lead,
          'period_under_review_start', _payload->>'period_under_review_start', 'period_under_review_end', _payload->>'period_under_review_end',
          'fieldwork_start', _payload->>'fieldwork_start', 'fieldwork_end', _payload->>'fieldwork_end'));
  _id := (_r->>'id')::uuid;
  UPDATE public.examinations SET plan_id = _p.id, plan_item_id = _i.id, domain_code = COALESCE(domain_code, 'PRUDENTIAL') WHERE id = _id;
  UPDATE public.supervisory_plan_item SET examination_id = _id, status = 'IN_PROGRESS', updated_at = now() WHERE id = _i.id;
  INSERT INTO public.supervisory_plan_event(plan_id, event_type, rationale, detail, actor_id)
  VALUES (_p.id, 'EXAMINATION_OPENED', 'Examination ' || COALESCE(_r->>'reference','') || ' opened for ' || COALESCE(_name,'the institution') || '.',
          jsonb_build_object('item_id', _i.id, 'examination_id', _id, 'reference', _r->>'reference', 'lead_examiner_id', _lead), _uid);
  INSERT INTO public.examination_events(examination_id, event_type, actor_id, notes, metadata)
  VALUES (_id, 'opened_from_plan', _uid, 'Opened from supervisory plan ' || COALESCE(_p.reference,''),
          jsonb_build_object('plan_id', _p.id, 'plan_reference', _p.reference, 'plan_item_id', _i.id));
  PERFORM public.create_notification(_lead, 'Examination assigned',
    'You are lead examiner of ' || COALESCE(_r->>'reference','an examination') || ' (' || COALESCE(_name,'') || '), opened from plan ' || COALESCE(_p.reference,'') || '.',
    'info', 'examination', _id::text);
  RETURN jsonb_build_object('id', _id, 'reference', _r->>'reference', 'plan_id', _p.id);
END $function$;
ALTER POLICY supervisory_plan_read ON public.supervisory_plan USING (is_super_admin(auth.uid()) OR ((NOT has_external_role(auth.uid())) AND ((has_any_permission(auth.uid(), ARRAY['supervisory_spine.view'::text, 'prudential_supervision.view'::text, 'aml_supervision.view'::text]) AND ((domain_code = 'AML_CFT'::text) OR supervisory_plan_scope_permits(auth.uid(), entity_ids, regulator_id, domain_code))) OR (has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AND regulatory_scope_allows(auth.uid(), 'market_conduct'::text, 'view'::text, regulator_id, sector_id, NULL::uuid, NULL::uuid, auth.uid())))));

CREATE OR REPLACE FUNCTION public.correspondence_record_in_scope(_user uuid,_type text,_source uuid,_entity uuid,_regulator uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT _user IS NOT NULL AND (public.is_super_admin(_user) OR CASE
 WHEN lower(COALESCE(_type,'')) LIKE 'aml%' THEN CASE WHEN _entity IS NOT NULL THEN public.institution_in_scope(_user,_entity,'case') WHEN _regulator IS NOT NULL THEN _regulator=ANY(public.institution_staff_regulators(_user)) ELSE false END
 WHEN lower(COALESCE(_type,'')) LIKE 'correspondence%' THEN false
 WHEN lower(COALESCE(_type,'')) IN ('application','applications') AND _source IS NOT NULL THEN EXISTS(SELECT 1 FROM public.applications ap WHERE ap.id=_source) AND public.application_within_responsibility(_user,_source)
 WHEN _source IS NOT NULL AND NULLIF(_type,'') IS NOT NULL THEN public.staff_record_in_scope(_user,_type,_source::text)
 WHEN _entity IS NOT NULL THEN public.module_entity_in_scope(_user,_entity,ARRAY['correspondence_management'])
 WHEN _regulator IS NOT NULL THEN _regulator=ANY(public.sec_user_regulators(_user,ARRAY['correspondence_management']))
 ELSE false END);
$$;
REVOKE ALL ON FUNCTION public.correspondence_record_in_scope(uuid,text,uuid,uuid,uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.correspondence_record_in_scope(uuid,text,uuid,uuid,uuid) TO service_role;
CREATE OR REPLACE FUNCTION public.correspondence_staff_thread_ids(_user uuid)
RETURNS uuid[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT COALESCE(array_agg(t.id),'{}'::uuid[]) FROM public.correspondence_threads t
 WHERE public.correspondence_staff_in_scope(_user,t.id,true);
$$;
CREATE OR REPLACE FUNCTION public.tg_correspondence_scope_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
 IF auth.uid() IS NULL THEN RETURN NEW; END IF;
 IF TG_OP='INSERT' THEN
  IF public.is_internal_staff(auth.uid()) AND (NEW.licensee_id IS NOT NULL OR NEW.source_id IS NOT NULL OR NEW.regulator_id IS NOT NULL) AND NOT public.correspondence_record_in_scope(auth.uid(),NEW.source_type,NEW.source_id,NEW.licensee_id,NEW.regulator_id) THEN
   RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
  RETURN NEW;
 END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_in_scope(auth.uid(),OLD.id,true) THEN
  RAISE EXCEPTION 'This conversation belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_can_work(auth.uid(),OLD.id) THEN
  RAISE EXCEPTION 'Your access to conversations is read only.' USING ERRCODE='42501'; END IF;
 IF NEW.assigned_officer_id IS NOT NULL AND NEW.assigned_officer_id IS DISTINCT FROM OLD.assigned_officer_id
    AND NOT public.correspondence_staff_in_scope(NEW.assigned_officer_id,OLD.id,false) THEN
  RAISE EXCEPTION 'The chosen officer is not authorised for this institution. Choose an officer of its regulator.' USING ERRCODE='42501'; END IF;
 IF public.is_internal_staff(auth.uid()) AND (NEW.licensee_id IS DISTINCT FROM OLD.licensee_id OR NEW.source_id IS DISTINCT FROM OLD.source_id OR NEW.source_type IS DISTINCT FROM OLD.source_type OR NEW.regulator_id IS DISTINCT FROM OLD.regulator_id) AND NOT public.correspondence_record_in_scope(auth.uid(),NEW.source_type,NEW.source_id,NEW.licensee_id,NEW.regulator_id) THEN
  RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 RETURN NEW;
END $function$;
CREATE OR REPLACE FUNCTION public.e360_section_in_scope(_user uuid, _entity uuid, _section text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 SELECT public.e360_section_allowed(_user,_section) AND (_section LIKE 'aml%' OR CASE
   WHEN _section IN ('overview','identity','business_profile','licences','ownership','relationships','governance','timeline','provenance') THEN public.institution_in_scope(_user,_entity,'record')
   ELSE public.module_entity_in_scope(_user,_entity,ARRAY[CASE
      WHEN _section LIKE 'fit_and_proper%' THEN 'fit_and_proper' WHEN _section IN ('prudential','risk','supervision') THEN 'prudential_supervision'
      WHEN _section='returns' THEN 'returns_management' WHEN _section='examinations' THEN 'inspection_management'
      WHEN _section='enforcement' THEN 'enforcement_management' WHEN _section='market_conduct' THEN 'market_conduct' ELSE 'none' END]) END) $function$;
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
               AND public.document_staff_right(auth.uid(), COALESCE(NULLIF(g.entity_type,''), CASE WHEN g.primary_entity_id IS NOT NULL THEN 'institution' END), g.entity_id::text)
               AND (COALESCE(g.confidentiality_classification,'entity') IN ('public','entity')
                    OR (g.confidentiality_classification = 'regulator_internal' AND public.dms_has('view_internal'))
                    OR (g.confidentiality_classification IN ('restricted','confidential','legal_privileged')
                        AND public.dms_has('view_restricted')))
               -- Institution scope: inside the officer's institutions, or (no institution yet / whole
               -- register) only with the document right meant for that.
               AND CASE
                     WHEN g.primary_entity_id IS NOT NULL THEN public.can_read_licensee(auth.uid(), g.primary_entity_id)
                       AND (lower(COALESCE(g.source_module,'')) LIKE 'aml%' OR CASE WHEN NULLIF(g.entity_type,'') IS NOT NULL AND lower(g.entity_type) NOT IN ('institution','entity','licensee') AND g.entity_id IS NOT NULL THEN public.staff_record_in_scope(auth.uid(),g.entity_type,g.entity_id::text) WHEN NULLIF(g.source_module,'') IS NOT NULL AND g.source_module<>'document_management' THEN public.module_entity_in_scope(auth.uid(),g.primary_entity_id,ARRAY[g.source_module]) ELSE public.institution_in_scope(auth.uid(),g.primary_entity_id,'case') END)
                     -- No institution recorded: the record the document is filed on decides; an unknown record opens nothing.
                     WHEN NULLIF(btrim(COALESCE(g.entity_id::text,'')),'') IS NOT NULL THEN public.staff_record_in_scope(auth.uid(), g.entity_type, g.entity_id::text)
                     ELSE public.dms_has('view') OR public.dms_has('bulk_manage') END)
           OR (g.primary_entity_id IS NOT NULL
               AND NOT public.is_doc_staff(auth.uid())
               AND COALESCE(g.confidentiality_classification,'entity') IN ('public','entity')
               AND public.can_current_user_access_licensee(g.primary_entity_id, NULL))
       END);
$function$;

CREATE OR REPLACE FUNCTION public.tg_correspondence_scope_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN

 IF TG_OP='INSERT' THEN
   IF lower(COALESCE(NEW.source_type,'')) LIKE 'aml%' OR public.activity_entry_is_aml(NEW.source_type,NEW.source_id::text) THEN

 IF auth.uid() IS NULL THEN RETURN NEW; END IF;
 IF TG_OP='INSERT' THEN
  IF NEW.licensee_id IS NOT NULL AND public.is_internal_staff(auth.uid()) AND NOT public.institution_in_scope(auth.uid(),NEW.licensee_id,'case') THEN
   RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
  RETURN NEW;
 END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_in_scope(auth.uid(),OLD.id,true) THEN
  RAISE EXCEPTION 'This conversation belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_can_work(auth.uid(),OLD.id) THEN
  RAISE EXCEPTION 'Your access to conversations is read only.' USING ERRCODE='42501'; END IF;
 IF NEW.assigned_officer_id IS NOT NULL AND NEW.assigned_officer_id IS DISTINCT FROM OLD.assigned_officer_id
    AND NOT public.correspondence_staff_in_scope(NEW.assigned_officer_id,OLD.id,false) THEN
  RAISE EXCEPTION 'The chosen officer is not authorised for this institution. Choose an officer of its regulator.' USING ERRCODE='42501'; END IF;
 IF NEW.licensee_id IS NOT NULL AND NEW.licensee_id IS DISTINCT FROM OLD.licensee_id AND public.is_internal_staff(auth.uid())
    AND NOT public.institution_in_scope(auth.uid(),NEW.licensee_id,'case') THEN
  RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 RETURN NEW;

   END IF;
 ELSE
   IF lower(COALESCE(OLD.source_type,'')) LIKE 'aml%' OR lower(COALESCE(NEW.source_type,'')) LIKE 'aml%' OR public.activity_entry_is_aml(OLD.source_type,OLD.source_id::text) OR public.activity_entry_is_aml(NEW.source_type,NEW.source_id::text) THEN

 IF auth.uid() IS NULL THEN RETURN NEW; END IF;
 IF TG_OP='INSERT' THEN
  IF NEW.licensee_id IS NOT NULL AND public.is_internal_staff(auth.uid()) AND NOT public.institution_in_scope(auth.uid(),NEW.licensee_id,'case') THEN
   RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
  RETURN NEW;
 END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_in_scope(auth.uid(),OLD.id,true) THEN
  RAISE EXCEPTION 'This conversation belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_can_work(auth.uid(),OLD.id) THEN
  RAISE EXCEPTION 'Your access to conversations is read only.' USING ERRCODE='42501'; END IF;
 IF NEW.assigned_officer_id IS NOT NULL AND NEW.assigned_officer_id IS DISTINCT FROM OLD.assigned_officer_id
    AND NOT public.correspondence_staff_in_scope(NEW.assigned_officer_id,OLD.id,false) THEN
  RAISE EXCEPTION 'The chosen officer is not authorised for this institution. Choose an officer of its regulator.' USING ERRCODE='42501'; END IF;
 IF NEW.licensee_id IS NOT NULL AND NEW.licensee_id IS DISTINCT FROM OLD.licensee_id AND public.is_internal_staff(auth.uid())
    AND NOT public.institution_in_scope(auth.uid(),NEW.licensee_id,'case') THEN
  RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 RETURN NEW;

   END IF;
 END IF;
 IF auth.uid() IS NULL THEN RETURN NEW; END IF;
 IF TG_OP='INSERT' THEN
  IF public.is_internal_staff(auth.uid()) AND (NEW.licensee_id IS NOT NULL OR NEW.source_id IS NOT NULL OR NEW.regulator_id IS NOT NULL) AND NOT public.correspondence_record_in_scope(auth.uid(),NEW.source_type,NEW.source_id,NEW.licensee_id,NEW.regulator_id) THEN
   RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
  RETURN NEW;
 END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_in_scope(auth.uid(),OLD.id,true) THEN
  RAISE EXCEPTION 'This conversation belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_can_work(auth.uid(),OLD.id) THEN
  RAISE EXCEPTION 'Your access to conversations is read only.' USING ERRCODE='42501'; END IF;
 IF NEW.assigned_officer_id IS NOT NULL AND (NEW.assigned_officer_id IS DISTINCT FROM OLD.assigned_officer_id OR NEW.licensee_id IS DISTINCT FROM OLD.licensee_id OR NEW.source_id IS DISTINCT FROM OLD.source_id OR NEW.source_type IS DISTINCT FROM OLD.source_type OR NEW.regulator_id IS DISTINCT FROM OLD.regulator_id) AND NOT (CASE WHEN NEW.licensee_id IS NULL AND NEW.source_id IS NULL AND NEW.regulator_id IS NULL THEN COALESCE(public.sec_user_regulators(NEW.created_by,ARRAY['correspondence_management']) && public.sec_user_regulators(NEW.assigned_officer_id,ARRAY['correspondence_management']),false) ELSE public.correspondence_record_in_scope(NEW.assigned_officer_id,NEW.source_type,NEW.source_id,NEW.licensee_id,NEW.regulator_id) END) THEN
  RAISE EXCEPTION 'The chosen officer is not authorised for this institution. Choose an officer of its regulator.' USING ERRCODE='42501'; END IF;
 IF public.is_internal_staff(auth.uid()) AND (NEW.licensee_id IS DISTINCT FROM OLD.licensee_id OR NEW.source_id IS DISTINCT FROM OLD.source_id OR NEW.source_type IS DISTINCT FROM OLD.source_type OR NEW.regulator_id IS DISTINCT FROM OLD.regulator_id) AND NOT public.correspondence_record_in_scope(auth.uid(),NEW.source_type,NEW.source_id,NEW.licensee_id,NEW.regulator_id) THEN
  RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 RETURN NEW;
END $function$;

CREATE OR REPLACE FUNCTION public.correspondence_staff_in_scope(_user uuid,_thread uuid,_personal boolean DEFAULT true)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT _user IS NOT NULL AND EXISTS(SELECT 1 FROM public.correspondence_threads t WHERE t.id=_thread AND (
 public.is_super_admin(_user)
 OR (_personal AND (t.assigned_officer_id=_user OR t.created_by=_user OR EXISTS(SELECT 1 FROM public.correspondence_thread_participants p WHERE p.thread_id=t.id AND p.user_id=_user AND p.is_internal)))
 OR CASE
 WHEN lower(COALESCE(t.source_type,'')) LIKE 'aml%' OR public.activity_entry_is_aml(t.source_type,t.source_id::text) THEN CASE WHEN t.licensee_id IS NOT NULL THEN public.institution_in_scope(_user,t.licensee_id,'case') WHEN t.regulator_id IS NOT NULL THEN t.regulator_id=ANY(public.institution_staff_regulators(_user)) ELSE COALESCE(public.is_internal_staff(t.created_by) AND public.institution_staff_regulators(t.created_by) && public.institution_staff_regulators(_user),false) END
 WHEN lower(COALESCE(t.source_type,'')) IN ('application','applications') AND t.source_id IS NOT NULL THEN EXISTS(SELECT 1 FROM public.applications ap WHERE ap.id=t.source_id) AND public.application_within_responsibility(_user,t.source_id)
 WHEN t.source_id IS NOT NULL AND NULLIF(t.source_type,'') IS NOT NULL THEN public.staff_record_in_scope(_user,t.source_type,t.source_id::text)
 WHEN t.licensee_id IS NOT NULL THEN public.module_entity_in_scope(_user,t.licensee_id,ARRAY['correspondence_management'])
 WHEN t.regulator_id IS NOT NULL THEN t.regulator_id=ANY(public.sec_user_regulators(_user,ARRAY['correspondence_management']))
 ELSE COALESCE(public.is_internal_staff(t.created_by) AND public.sec_user_regulators(t.created_by,ARRAY['correspondence_management']) && public.sec_user_regulators(_user,ARRAY['correspondence_management']),false) END));
$$;
CREATE OR REPLACE FUNCTION public.e360_section_in_scope(_user uuid,_entity uuid,_section text)
RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public AS $$
DECLARE mods text[];
BEGIN
 IF NOT public.e360_section_allowed(_user,_section) THEN RETURN false; END IF;
 IF _section LIKE 'aml%' THEN RETURN true; END IF;
 IF _section IN ('overview','identity','business_profile','licences','ownership','relationships','governance','timeline','provenance') THEN RETURN public.institution_in_scope(_user,_entity,'record'); END IF;
 mods:=CASE WHEN _section LIKE 'fit_and_proper%' THEN ARRAY['fit_and_proper']
 WHEN _section IN ('prudential','risk','supervision') THEN ARRAY['prudential_supervision']
 WHEN _section='returns' THEN ARRAY['returns_management']
 WHEN _section='examinations' THEN ARRAY['inspection_management','prudential_supervision']
 WHEN _section='enforcement' THEN ARRAY['enforcement_management']
 WHEN _section='market_conduct' THEN ARRAY['market_conduct','complaint_management']
 WHEN _section='resilience' THEN ARRAY['operational_resilience','prudential_supervision']
 WHEN _section='regulatory_requests' THEN ARRAY['regulatory_requests','entity_structure']
 WHEN _section='correspondence' THEN ARRAY['correspondence_management','coordination']
 WHEN _section='documents' THEN ARRAY['document_management','entity_structure','licensee_management']
 ELSE '{}'::text[] END;
 IF cardinality(mods)=0 THEN RETURN false; END IF;
 RETURN public.module_entity_in_scope(_user,_entity,mods);
END $$;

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
  IF NOT public.e360_section_in_scope(u,_entity_id,_section) THEN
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
      FROM public.correspondence_threads t WHERE t.licensee_id = _entity_id AND public.correspondence_staff_in_scope(u,t.id,true)
      ORDER BY COALESCE(t.last_message_at, t.created_at) DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'documents' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', d.id, 'file_name', d.file_name,
        'file_path', d.file_path, 'file_size', d.file_size, 'mime_type', d.mime_type,
        'uploaded_at', d.created_at) AS x
      FROM public.documents d
      WHERE d.entity_id = _entity_id AND public.document_staff_right(u,d.entity_type,d.entity_id::text) AND public.document_source_in_scope(u,d.entity_type,d.entity_id::text)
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

DO $preserve$ BEGIN
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM applications t)<>'7f8a8b1b2257eb1bb4cd543c863ac8d9' THEN RAISE EXCEPTION 'data changed: applications'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM licenses t)<>'2c0fbf780dca5d48f93ccbf846c07720' THEN RAISE EXCEPTION 'data changed: licenses'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM profiles t)<>'199ca310e3e52b0fa49621a29c921283' THEN RAISE EXCEPTION 'data changed: profiles'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM staff_portfolios t)<>'25e2712b6247aeeb01f414f9fdfa5fd4' THEN RAISE EXCEPTION 'data changed: staff_portfolios'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM staff_portfolio_scopes t)<>'7f885e76c950ddfb761ba84b5633dcba' THEN RAISE EXCEPTION 'data changed: staff_portfolio_scopes'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM sec_roles t)<>'87afeb4a98c6375abddcbb493f100c3b' THEN RAISE EXCEPTION 'data changed: sec_roles'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY user_id,role_id),'empty')) FROM sec_user_roles t)<>'d54bb2a25e0286cd52d23a3d357b8845' THEN RAISE EXCEPTION 'data changed: sec_user_roles'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM regulators t)<>'c11d9f2c1e4ee244a327d61e5fca92e0' THEN RAISE EXCEPTION 'data changed: regulators'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM sectors t)<>'6ce8b6c79df06f5dac49bf099f5cc6a2' THEN RAISE EXCEPTION 'data changed: sectors'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY id),'empty')) FROM approval_steps t)<>'cf339e6ea8bc73d5cfa30cbf6dfbff96' THEN RAISE EXCEPTION 'data changed: approval_steps'; END IF;
IF (SELECT md5(COALESCE(string_agg(md5(to_jsonb(t)::text),'|' ORDER BY created_at),'empty')) FROM drizzle.__drizzle_migrations t)<>'52addafd66da4a282c742fb256b48aba' THEN RAISE EXCEPTION 'data changed: drizzle.__drizzle_migrations'; END IF;
RAISE NOTICE 'PASS fingerprints unchanged for 11 record/configuration/permission/history populations'; END $preserve$;
DO $end$ BEGIN IF has_function_privilege('authenticated','public.sec_user_regulators(uuid,text[])','execute') THEN RAISE EXCEPTION 'scope helper exposed after replay'; END IF; RAISE NOTICE 'PASS all six correction migrations replayed on populated data'; RAISE EXCEPTION 'EXPECTED_REHEARSAL_ROLLBACK: all trial changes discarded'; END $end$;
