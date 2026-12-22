-- Modules 12-13 (2026-12-22): risk-based annual supervisory plan, governed plan changes, plan visibility by supervisory scope.

ALTER TABLE public.supervisory_plan
  ADD COLUMN IF NOT EXISTS risk_basis jsonb NOT NULL DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS resource_days numeric;
ALTER TABLE public.supervisory_plan_item
  ADD COLUMN IF NOT EXISTS entity_id uuid REFERENCES public.licensees(id),
  ADD COLUMN IF NOT EXISTS priority text,
  ADD COLUMN IF NOT EXISTS planned_days numeric,
  ADD COLUMN IF NOT EXISTS engagement_type text,
  ADD COLUMN IF NOT EXISTS examination_id uuid REFERENCES public.examinations(id),
  ADD COLUMN IF NOT EXISTS original_due_date date,
  ADD COLUMN IF NOT EXISTS completion_note text;

CREATE TABLE IF NOT EXISTS public.supervisory_plan_change (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  plan_id uuid NOT NULL REFERENCES public.supervisory_plan(id),
  item_id uuid REFERENCES public.supervisory_plan_item(id),
  change_type text NOT NULL CHECK (change_type IN ('REASSIGN','DEFER','SCOPE')),
  from_value jsonb NOT NULL DEFAULT '{}'::jsonb,
  to_value jsonb NOT NULL DEFAULT '{}'::jsonb,
  reason text NOT NULL CHECK (length(btrim(reason)) >= 10),
  status text NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING','APPROVED','REJECTED')),
  requested_by uuid NOT NULL,
  requested_at timestamptz NOT NULL DEFAULT now(),
  decided_by uuid,
  decided_at timestamptz,
  decision_reason text
);
GRANT SELECT ON public.supervisory_plan_change TO authenticated;
GRANT ALL ON public.supervisory_plan_change TO service_role;
ALTER TABLE public.supervisory_plan_change ENABLE ROW LEVEL SECURITY;
-- Readable with the plan; written only by the governed routines below.
CREATE POLICY supervisory_plan_change_read ON public.supervisory_plan_change FOR SELECT TO authenticated
  USING (EXISTS (SELECT 1 FROM public.supervisory_plan p WHERE p.id = supervisory_plan_change.plan_id));
CREATE UNIQUE INDEX IF NOT EXISTS supervisory_plan_change_one_pending_per_item
  ON public.supervisory_plan_change (item_id, change_type) WHERE status = 'PENDING' AND item_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS supervisory_plan_change_one_pending_scope
  ON public.supervisory_plan_change (plan_id) WHERE status = 'PENDING' AND change_type = 'SCOPE';

-- Plan visibility follows supervisory scope (DEF-E3-83). AML/CFT plans keep their existing rule (certification freeze).
CREATE OR REPLACE FUNCTION public.supervisory_plan_scope_permits(_uid uuid, _entity_ids uuid[], _regulator_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT public.is_super_admin(_uid)
      OR public.has_permission(_uid, 'supervisory_spine', 'view_all_entities')
      OR public.has_permission(_uid, 'prudential_supervision', 'view_all_entities')
      OR (COALESCE(cardinality(_entity_ids), 0) = 0
          AND (_regulator_id IS NULL OR _regulator_id = ANY (public.sec_user_regulators(_uid))))
      OR EXISTS (SELECT 1 FROM unnest(COALESCE(_entity_ids, '{}'::uuid[])) e(id)
                  WHERE public.user_has_entity_assignment(_uid, e.id));
$$;
REVOKE ALL ON FUNCTION public.supervisory_plan_scope_permits(uuid, uuid[], uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.supervisory_plan_scope_permits(uuid, uuid[], uuid) TO authenticated, service_role;

ALTER POLICY supervisory_plan_read ON public.supervisory_plan USING (
  is_super_admin(auth.uid())
  OR ((NOT has_external_role(auth.uid())) AND (
        (has_any_permission(auth.uid(), ARRAY['supervisory_spine.view'::text, 'prudential_supervision.view'::text, 'aml_supervision.view'::text])
          AND (domain_code = 'AML_CFT' OR public.supervisory_plan_scope_permits(auth.uid(), entity_ids, regulator_id)))
        OR (has_permission(auth.uid(), 'market_conduct'::text, 'view'::text)
          AND regulatory_scope_allows(auth.uid(), 'market_conduct'::text, 'view'::text, regulator_id, sector_id, NULL::uuid, NULL::uuid, auth.uid()))))
);

CREATE OR REPLACE FUNCTION public.supervisory_plan_priority_for_rating(_rating text)
RETURNS text LANGUAGE sql IMMUTABLE SET search_path TO 'public' AS $$
  SELECT CASE WHEN left(btrim(COALESCE(_rating,'')),1) IN ('4','5') THEN 'HIGH'
              WHEN left(btrim(COALESCE(_rating,'')),1) = '3' THEN 'PLANNED'
              WHEN left(btrim(COALESCE(_rating,'')),1) IN ('1','2') THEN 'MONITOR'
              ELSE NULL END;
$$;

-- Risk-based annual plan: every planned institution needs a published risk rating; priority follows the rating.
CREATE OR REPLACE FUNCTION public.supervisory_annual_plan_create(_period_label text, _title text, _objective text, _scope text,
  _start_date date, _target_completion date, _activities jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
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
    IF _owner IS NULL OR NOT public.is_internal_staff(_owner)
       OR NOT (public.is_super_admin(_owner) OR public.user_has_entity_assignment(_owner, _entity)) THEN
      RAISE EXCEPTION 'officer_not_eligible: the officer assigned to % must be a staff member responsible for that institution', _name USING ERRCODE='22023'; END IF;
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
END $$;

-- A plan that has planned activities cannot be submitted or approved once an activity lost its officer or date.
CREATE OR REPLACE FUNCTION public.supervisory_plan_submit_guard() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF NEW.status IS DISTINCT FROM OLD.status AND NEW.status IN ('APPROVED','ACTIVE')
     AND EXISTS (SELECT 1 FROM public.supervisory_plan_change c WHERE c.plan_id = NEW.id AND c.status = 'PENDING') THEN
    RAISE EXCEPTION 'plan_change_pending: decide the pending plan changes first' USING ERRCODE='22023';
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_supervisory_plan_submit_guard ON public.supervisory_plan;
CREATE TRIGGER trg_supervisory_plan_submit_guard BEFORE UPDATE OF status ON public.supervisory_plan
  FOR EACH ROW EXECUTE FUNCTION public.supervisory_plan_submit_guard();

-- Plan change: reassign an activity, defer it, or amend the plan scope. Draft plans change at once; otherwise another officer approves.
CREATE OR REPLACE FUNCTION public.supervisory_plan_change_apply(_change_id uuid, _actor uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE _c public.supervisory_plan_change; _ref text;
BEGIN
  SELECT * INTO _c FROM public.supervisory_plan_change WHERE id = _change_id;
  SELECT reference INTO _ref FROM public.supervisory_plan WHERE id = _c.plan_id;
  IF _c.change_type = 'REASSIGN' THEN
    UPDATE public.supervisory_plan_item SET owner_id = (_c.to_value->>'owner_id')::uuid, updated_at = now() WHERE id = _c.item_id;
    PERFORM public.create_notification((_c.to_value->>'owner_id')::uuid, 'Supervisory activity assigned',
      'A planned activity in plan ' || _ref || ' has been reassigned to you.', 'info', 'supervisory_plan', _c.plan_id::text);
    IF NULLIF(_c.from_value->>'owner_id','') IS NOT NULL THEN
      PERFORM public.create_notification((_c.from_value->>'owner_id')::uuid, 'Supervisory activity reassigned',
        'A planned activity in plan ' || _ref || ' is no longer assigned to you.', 'info', 'supervisory_plan', _c.plan_id::text);
    END IF;
  ELSIF _c.change_type = 'DEFER' THEN
    UPDATE public.supervisory_plan_item SET due_date = (_c.to_value->>'due_date')::date, updated_at = now() WHERE id = _c.item_id;
    PERFORM public.create_notification(i.owner_id, 'Supervisory activity deferred',
      'A planned activity in plan ' || _ref || ' is now due ' || (_c.to_value->>'due_date') || '.', 'info', 'supervisory_plan', _c.plan_id::text)
      FROM public.supervisory_plan_item i WHERE i.id = _c.item_id AND i.owner_id IS NOT NULL;
  ELSE
    UPDATE public.supervisory_plan SET scope = _c.to_value->>'scope', updated_at = now() WHERE id = _c.plan_id;
  END IF;
  INSERT INTO public.supervisory_plan_event(plan_id, event_type, rationale, detail, actor_id)
  VALUES (_c.plan_id, 'PLAN_CHANGE_APPLIED', _c.reason,
          jsonb_build_object('change_id', _c.id, 'change_type', _c.change_type, 'item_id', _c.item_id, 'from', _c.from_value, 'to', _c.to_value), _actor);
END $$;
REVOKE ALL ON FUNCTION public.supervisory_plan_change_apply(uuid, uuid) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.supervisory_plan_change_request(_plan_id uuid, _item_id uuid, _change_type text,
  _new_owner_id uuid DEFAULT NULL, _new_due_date date DEFAULT NULL, _new_scope text DEFAULT NULL, _reason text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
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
    IF NOT public.is_internal_staff(_new_owner_id)
       OR NOT (public.is_super_admin(_new_owner_id) OR _i.entity_id IS NULL OR public.user_has_entity_assignment(_new_owner_id, _i.entity_id)) THEN
      RAISE EXCEPTION 'officer_not_eligible: the officer must be a staff member responsible for that institution' USING ERRCODE='22023'; END IF;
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
END $$;

CREATE OR REPLACE FUNCTION public.supervisory_plan_change_decide(_change_id uuid, _decision text, _reason text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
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
END $$;

-- Follow-up: the assigned officer (or a supervisor in scope) starts or completes a planned activity.
CREATE OR REPLACE FUNCTION public.supervisory_plan_activity_set_status(_item_id uuid, _status text, _note text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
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
END $$;

-- Calendar and follow-up read model: overdue is decided by the server, visibility by the plan rule.
CREATE OR REPLACE VIEW public.supervisory_plan_schedule WITH (security_invoker = true) AS
SELECT i.id AS item_id, i.plan_id, p.reference AS plan_reference, p.title AS plan_title, p.status AS plan_status, p.period_label,
       i.title, i.entity_id, l.name AS entity_name, i.engagement_type, i.priority, i.planned_days, i.owner_id,
       COALESCE(o.full_name, o.email) AS owner_name, i.due_date, i.original_due_date, i.status, i.completed_at, i.examination_id,
       (i.status NOT IN ('COMPLETED','CANCELLED') AND i.due_date IS NOT NULL AND i.due_date < CURRENT_DATE) AS is_overdue,
       CASE WHEN i.status = 'COMPLETED' THEN 'COMPLETED' WHEN i.status = 'CANCELLED' THEN 'CANCELLED'
            WHEN i.due_date IS NOT NULL AND i.due_date < CURRENT_DATE THEN 'OVERDUE' ELSE 'SCHEDULED' END AS bucket
  FROM public.supervisory_plan_item i
  JOIN public.supervisory_plan p ON p.id = i.plan_id
  LEFT JOIN public.licensees l ON l.id = i.entity_id
  LEFT JOIN public.profiles o ON o.id = i.owner_id
 WHERE i.item_type = 'ACTIVITY';
GRANT SELECT ON public.supervisory_plan_schedule TO authenticated;

-- Officers who may be assigned to an institution's planned activity (names only, staff in scope of the caller's plan work).
CREATE OR REPLACE FUNCTION public.supervisory_plan_eligible_officers(_entity_id uuid)
RETURNS TABLE(user_id uuid, full_name text) LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT p.id, COALESCE(p.full_name, p.email)
    FROM public.profiles p
   WHERE public.supervisory_entity_scope_permits(auth.uid(), _entity_id)
     AND public.has_any_permission(auth.uid(), ARRAY['supervisory_spine.view','prudential_supervision.view'])
     AND p.status = 'active' AND public.is_internal_staff(p.id)
     AND public.user_has_entity_assignment(p.id, _entity_id)
   ORDER BY 2;
$$;

REVOKE ALL ON FUNCTION public.supervisory_annual_plan_create(text,text,text,text,date,date,jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.supervisory_annual_plan_create(text,text,text,text,date,date,jsonb) TO authenticated, service_role;
REVOKE ALL ON FUNCTION public.supervisory_plan_change_request(uuid,uuid,text,uuid,date,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.supervisory_plan_change_request(uuid,uuid,text,uuid,date,text,text) TO authenticated, service_role;
REVOKE ALL ON FUNCTION public.supervisory_plan_change_decide(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.supervisory_plan_change_decide(uuid,text,text) TO authenticated, service_role;
REVOKE ALL ON FUNCTION public.supervisory_plan_activity_set_status(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.supervisory_plan_activity_set_status(uuid,text,text) TO authenticated, service_role;
REVOKE ALL ON FUNCTION public.supervisory_plan_eligible_officers(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.supervisory_plan_eligible_officers(uuid) TO authenticated, service_role;
REVOKE ALL ON FUNCTION public.supervisory_plan_submit_guard() FROM PUBLIC, anon, authenticated;
CREATE INDEX IF NOT EXISTS supervisory_plan_change_plan_idx ON public.supervisory_plan_change (plan_id);
CREATE INDEX IF NOT EXISTS supervisory_plan_item_entity_idx ON public.supervisory_plan_item (entity_id);
CREATE INDEX IF NOT EXISTS supervisory_plan_item_owner_idx ON public.supervisory_plan_item (owner_id);
CREATE INDEX IF NOT EXISTS supervisory_plan_item_examination_idx ON public.supervisory_plan_item (examination_id);
