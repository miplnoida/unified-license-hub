CREATE OR REPLACE FUNCTION public.examination_child_write_allowed(_uid uuid, _examination_id uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT NOT public.examination_is_prudential(_examination_id)
      OR public.is_super_admin(_uid)
      OR ((public.examination_action_allowed(_uid, _examination_id, 'edit', false)
           OR public.examination_action_allowed(_uid, _examination_id, 'workflow_action', false))
          AND EXISTS (SELECT 1 FROM public.examinations e
                       WHERE e.id = _examination_id
                         AND public.can_read_examination(_uid, e.entity_id)
                         AND public.supervisory_entity_scope_permits(_uid, e.entity_id)));
$f$;

CREATE OR REPLACE FUNCTION public.examination_scoping_guard()
 RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $f$
DECLARE _uid uuid := auth.uid(); _changed boolean; _approving boolean;
BEGIN
  IF _uid IS NULL OR NOT public.examination_is_prudential(NEW.examination_id) THEN RETURN NEW; END IF;
  IF NOT public.examination_child_write_allowed(_uid, NEW.examination_id) THEN
    RAISE EXCEPTION 'not_authorized: this examination is outside your supervisory scope' USING ERRCODE='42501'; END IF;
  IF TG_OP = 'UPDATE' THEN
    _changed := (NEW.objectives, NEW.risk_focus_areas, NEW.legal_basis, NEW.scope_exclusions, NEW.budget_days, NEW.methodology)
                IS DISTINCT FROM (OLD.objectives, OLD.risk_focus_areas, OLD.legal_basis, OLD.scope_exclusions, OLD.budget_days, OLD.methodology);
    IF OLD.approved_at IS NOT NULL THEN
      IF _changed OR NEW.approved_at IS DISTINCT FROM OLD.approved_at OR NEW.approved_by IS DISTINCT FROM OLD.approved_by THEN
        RAISE EXCEPTION 'scope_already_approved: the approved scope cannot be changed' USING ERRCODE='22023'; END IF;
      NEW.prepared_by := OLD.prepared_by; NEW.prepared_at := OLD.prepared_at; NEW.last_edited_by := OLD.last_edited_by;
      RETURN NEW;
    END IF;
    NEW.prepared_by := COALESCE(OLD.prepared_by, _uid); NEW.prepared_at := COALESCE(OLD.prepared_at, now());
    NEW.last_edited_by := CASE WHEN _changed THEN _uid ELSE OLD.last_edited_by END;
  ELSE
    _changed := true;
    NEW.prepared_by := _uid; NEW.prepared_at := now(); NEW.last_edited_by := _uid;
  END IF;
  _approving := NEW.approved_at IS NOT NULL OR NEW.approved_by IS NOT NULL;
  IF _approving THEN
    IF _changed THEN
      RAISE EXCEPTION 'scope_changed_on_approval: save the scope first; a different officer then approves it' USING ERRCODE='22023'; END IF;
    IF NOT (public.is_super_admin(_uid) OR public.can_act_on_examination(_uid, 'workflow_action')) THEN
      RAISE EXCEPTION 'not_authorized: examination approval authority for this institution is required' USING ERRCODE='42501'; END IF;
    IF _uid = NEW.prepared_by OR _uid = NEW.last_edited_by THEN
      RAISE EXCEPTION 'not_authorized: the scope must be approved by an officer who did not prepare or edit it' USING ERRCODE='42501'; END IF;
    IF length(btrim(COALESCE(NEW.objectives,''))) < 10 OR COALESCE(cardinality(NEW.risk_focus_areas),0) = 0 THEN
      RAISE EXCEPTION 'scope_incomplete: record the objectives and at least one risk focus area before approval' USING ERRCODE='22023'; END IF;
    NEW.approved_by := _uid; NEW.approved_at := now();
    INSERT INTO public.examination_events(examination_id, event_type, actor_id, notes, metadata)
    VALUES (NEW.examination_id, 'scope_approved', _uid, 'Examination scope approved',
            jsonb_build_object('prepared_by', NEW.prepared_by, 'approved_by', _uid));
  END IF;
  RETURN NEW;
END $f$;

CREATE OR REPLACE FUNCTION public.examination_team_conflict_guard()
 RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $f$
DECLARE _entity uuid;
BEGIN
  IF auth.uid() IS NULL OR NOT public.examination_is_prudential(NEW.examination_id) THEN RETURN NEW; END IF;
  IF TG_OP = 'INSERT' THEN
    SELECT entity_id INTO _entity FROM public.examinations WHERE id = NEW.examination_id;
    IF NEW.user_id IS NOT NULL AND NOT (public.is_super_admin(NEW.user_id)
         OR (public.is_internal_staff(NEW.user_id) AND public.user_has_entity_assignment(NEW.user_id, _entity))) THEN
      RAISE EXCEPTION 'member_out_of_scope: only staff responsible for this institution can join its examination team' USING ERRCODE='22023'; END IF;
  END IF;
  IF COALESCE(NEW.conflict_declared, false) THEN
    IF length(btrim(COALESCE(NEW.conflict_notes,''))) < 10 THEN
      RAISE EXCEPTION 'conflict_details_required: describe the declared conflict of interest in at least 10 characters' USING ERRCODE='22023'; END IF;
    IF NEW.team_role IN ('lead_examiner','reviewer') THEN
      RAISE EXCEPTION 'conflict_restricts_role: a member with a declared conflict of interest cannot lead or review this examination' USING ERRCODE='22023'; END IF;
  END IF;
  RETURN NEW;
END $f$;