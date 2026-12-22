CREATE OR REPLACE FUNCTION public.supervisory_plan_officer_eligible(_officer uuid, _entity_id uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT _officer IS NOT NULL
     AND public.is_internal_staff(_officer)
     AND EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _officer AND p.status = 'active')
     AND (public.is_super_admin(_officer)
          OR (public.has_any_permission(_officer, ARRAY['supervisory_spine.view','prudential_supervision.view'])
              AND (_entity_id IS NULL OR public.user_has_entity_assignment(_officer, _entity_id))));
$f$;
REVOKE ALL ON FUNCTION public.supervisory_plan_officer_eligible(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.supervisory_plan_officer_eligible(uuid, uuid) TO authenticated, service_role;
COMMENT ON FUNCTION public.supervisory_plan_officer_eligible(uuid, uuid) IS 'One rule for who may own a planned supervisory activity: active staff, responsible for the institution, able to open supervisory plans.';

CREATE OR REPLACE FUNCTION public.supervisory_plan_eligible_officers(_entity_id uuid)
 RETURNS TABLE(user_id uuid, full_name text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT p.id, COALESCE(p.full_name, p.email)
    FROM public.profiles p
   WHERE public.supervisory_entity_scope_permits(auth.uid(), _entity_id)
     AND public.has_any_permission(auth.uid(), ARRAY['supervisory_spine.view','prudential_supervision.view'])
     AND NOT public.is_super_admin(p.id)
     AND public.supervisory_plan_officer_eligible(p.id, _entity_id)
   ORDER BY 2;
$function$;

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

CREATE OR REPLACE FUNCTION public.supervisory_annual_plan_create(_period_label text, _title text, _objective text, _scope text, _start_date date, _target_completion date, _activities jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _a jsonb; _entity uuid; _owner uuid; _days numeric; _due date; _eng text;
        _entities uuid[] := '{}'; _regs uuid[]; _reg uuid; _ror record; _basis jsonb := '[]'::jsonb;
        _prio text; _top text; _res jsonb; _plan uuid; _total numeric := 0; _name text;
BEGIN
  _uid := public.supervisory_spine_require(ARRAY['supervisory_spine.create','prudential_supervision.record_camels_assessment']);
  IF COALESCE(btrim(_period_label),'') !~ '^\d{4}$' THEN
    RAISE EXCEPTION 'period_required: the plan year must be four digits' USING ERRCODE='22023'; END IF;
  IF length(btrim(COALESCE(_title,''))) < 5 THEN
    RAISE EXCEPTION 'title_required: a plan title of at least 5 characters is required' USING ERRCODE='22023'; END IF;
  IF length(btrim(COALESCE(_objective,''))) < 10 THEN
    RAISE EXCEPTION 'objective_required: the supervisory objective must be recorded' USING ERRCODE='22023'; END IF;
  IF _start_date IS NULL OR _target_completion IS NULL OR _target_completion <= _start_date THEN
    RAISE EXCEPTION 'dates_invalid: the plan needs a start date and a later completion date' USING ERRCODE='22023'; END IF;
  IF _activities IS NULL OR jsonb_typeof(_activities) <> 'array' OR jsonb_array_length(_activities) = 0 THEN
    RAISE EXCEPTION 'activities_required: plan at least one supervisory activity' USING ERRCODE='22023'; END IF;

  FOR _a IN SELECT * FROM jsonb_array_elements(_activities) LOOP
    _entity := NULLIF(_a->>'entity_id','')::uuid;
    _owner := NULLIF(_a->>'owner_id','')::uuid;
    _days := NULLIF(_a->>'planned_days','')::numeric;
    _due := NULLIF(_a->>'due_date','')::date;
    _eng := upper(btrim(COALESCE(_a->>'engagement_type','')));
    SELECT name INTO _name FROM public.licensees WHERE id = _entity;
    IF _name IS NULL THEN RAISE EXCEPTION 'not_found: institution' USING ERRCODE='22023'; END IF;
    IF _entity = ANY (_entities) THEN
      RAISE EXCEPTION 'duplicate_institution: % is planned more than once', _name USING ERRCODE='22023'; END IF;
    PERFORM public.supervisory_entity_scope_check(_uid, _entity);
    _regs := public.sec_entity_regulators(_entity);
    IF _reg IS NULL THEN _reg := _regs[1];
    ELSIF NOT (_reg = ANY (_regs)) THEN
      RAISE EXCEPTION 'mixed_regulators: an annual plan covers the institutions of one regulator' USING ERRCODE='22023'; END IF;
    SELECT r.id, r.overall_rating, r.version_number, r.published_at, r.assessment_id INTO _ror
      FROM public.prudential_risk_of_record r WHERE r.entity_id = _entity AND r.is_current LIMIT 1;
    IF _ror.id IS NULL THEN
      RAISE EXCEPTION 'risk_rating_missing: % has no published risk rating', _name USING ERRCODE='22023'; END IF;
    _prio := public.supervisory_plan_priority_for_rating(_ror.overall_rating);
    IF _prio IS NULL THEN
      RAISE EXCEPTION 'risk_rating_missing: the published rating of % cannot be read', _name USING ERRCODE='22023'; END IF;
    IF NOT EXISTS (SELECT 1 FROM jsonb_array_elements(public.supervisory_engagement_types()) t(v) WHERE t.v->>'value' = _eng) THEN
      RAISE EXCEPTION 'engagement_type_not_canonical: choose the type of activity for %', _name USING ERRCODE='22023'; END IF;
    IF NOT public.supervisory_plan_officer_eligible(_owner, _entity) THEN
      RAISE EXCEPTION 'officer_not_eligible: the officer assigned to % must be a staff member responsible for that institution who can open supervisory plans', _name USING ERRCODE='22023'; END IF;
    IF _days IS NULL OR _days <= 0 OR _days > 365 THEN
      RAISE EXCEPTION 'planned_days_invalid: planned days for % must be between 1 and 365', _name USING ERRCODE='22023'; END IF;
    IF _due IS NULL OR _due < _start_date OR _due > _target_completion THEN
      RAISE EXCEPTION 'due_date_invalid: the due date for % must fall inside the plan period', _name USING ERRCODE='22023'; END IF;
    _entities := _entities || _entity;
    _total := _total + _days;
    _top := CASE WHEN _prio = 'HIGH' OR _top = 'HIGH' THEN 'HIGH'
                 WHEN _prio = 'PLANNED' OR _top = 'PLANNED' THEN 'PLANNED' ELSE 'MONITOR' END;
    _basis := _basis || jsonb_build_object('entity_id', _entity, 'entity_name', _name, 'risk_of_record_id', _ror.id,
      'rating', _ror.overall_rating, 'version_number', _ror.version_number, 'published_at', _ror.published_at,
      'assessment_id', _ror.assessment_id, 'priority', _prio);
  END LOOP;

  IF EXISTS (SELECT 1 FROM public.supervisory_plan p
              WHERE p.planning_period = 'annual' AND p.period_label = btrim(_period_label) AND p.domain_code = 'PRUDENTIAL'
                AND p.regulator_id IS NOT DISTINCT FROM _reg AND jsonb_array_length(p.risk_basis) > 0
                AND p.status NOT IN ('CANCELLED')) THEN
    RAISE EXCEPTION 'annual_plan_exists: an annual plan for % already exists for this regulator', btrim(_period_label) USING ERRCODE='22023'; END IF;

  _res := public.supervisory_plan_open(
    _title := btrim(_title), _domain_code := 'PRUDENTIAL',
    _factual_basis := 'Risk-based annual supervisory plan ' || btrim(_period_label) || ' built from the published risk ratings of ' || cardinality(_entities) || ' institution(s).',
    _objective := btrim(_objective), _entity_ids := _entities, _planning_period := 'annual',
    _period_label := btrim(_period_label), _lead_officer_id := _uid, _priority := _top,
    _start_date := _start_date, _target_completion := _target_completion);
  _plan := (_res->>'id')::uuid;
  UPDATE public.supervisory_plan SET risk_basis = _basis, resource_days = _total, regulator_id = COALESCE(_reg, regulator_id),
         scope = NULLIF(btrim(COALESCE(_scope,'')),'') WHERE id = _plan;

  FOR _a IN SELECT * FROM jsonb_array_elements(_activities) LOOP
    _entity := (_a->>'entity_id')::uuid;
    INSERT INTO public.supervisory_plan_item(plan_id, title, detail, due_date, original_due_date, status, item_type, owner_id, source, created_by,
      entity_id, priority, planned_days, engagement_type)
    SELECT _plan, (SELECT t.v->>'label' FROM jsonb_array_elements(public.supervisory_engagement_types()) t(v) WHERE t.v->>'value' = upper(btrim(_a->>'engagement_type'))) || ' — ' || l.name,
           NULLIF(btrim(COALESCE(_a->>'detail','')),''), (_a->>'due_date')::date, (_a->>'due_date')::date, 'PENDING', 'ACTIVITY',
           (_a->>'owner_id')::uuid, 'PLAN', _uid, _entity,
           (SELECT b->>'priority' FROM jsonb_array_elements(_basis) b WHERE (b->>'entity_id')::uuid = _entity),
           (_a->>'planned_days')::numeric, upper(btrim(_a->>'engagement_type'))
      FROM public.licensees l WHERE l.id = _entity;
    PERFORM public.create_notification((_a->>'owner_id')::uuid, 'Supervisory activity assigned',
      'You are assigned a planned activity in annual plan ' || (_res->>'reference') || ', due ' || (_a->>'due_date') || '.',
      'info', 'supervisory_plan', _plan::text);
  END LOOP;

  INSERT INTO public.supervisory_plan_event(plan_id, event_type, rationale, detail, actor_id)
  VALUES (_plan, 'RISK_BASIS_RECORDED', 'Published risk ratings recorded as the basis of the plan.',
          jsonb_build_object('risk_basis', _basis, 'resource_days', _total), _uid);
  RETURN _res || jsonb_build_object('resource_days', _total, 'activities', jsonb_array_length(_activities));
END $function$;
