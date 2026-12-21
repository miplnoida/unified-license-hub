-- Breach records stay append-only, except the one-time link to the enforcement case, set only by the governed commands.
CREATE OR REPLACE FUNCTION public.tg_return_threshold_breach_guard()
RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public' AS $fn$
BEGIN
  IF TG_OP = 'UPDATE'
     AND current_setting('app.breach_escalation_link', true) = 'on'
     AND OLD.escalated_enforcement_id IS NULL
     AND NEW.escalated_enforcement_id IS NOT NULL
     AND (to_jsonb(NEW) - 'escalated_enforcement_id' - 'escalated_at' - 'escalated_by')
       = (to_jsonb(OLD) - 'escalated_enforcement_id' - 'escalated_at' - 'escalated_by') THEN
    RETURN NEW;
  END IF;
  RAISE EXCEPTION 'Audit tables are append-only: % on return_threshold_breaches is not permitted', TG_OP USING ERRCODE = '42501';
END $fn$;

DROP TRIGGER IF EXISTS tg_rtb_no_update ON public.return_threshold_breaches;
CREATE TRIGGER tg_rtb_no_update BEFORE DELETE OR UPDATE ON public.return_threshold_breaches
  FOR EACH ROW EXECUTE FUNCTION public.tg_return_threshold_breach_guard();

CREATE OR REPLACE FUNCTION public.prudential_breach_link_enforcement(_breach_id uuid, _enforcement_id uuid, _reason text DEFAULT NULL::text)
 RETURNS return_threshold_breaches
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_before public.return_threshold_breaches; v_after public.return_threshold_breaches;
BEGIN
  SELECT * INTO v_before FROM public.return_threshold_breaches WHERE id = _breach_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'breach % not found', _breach_id USING ERRCODE='P0002'; END IF;
  PERFORM public.prudential_enforce('initiate_supervisory_action', v_before.entity_id);
  IF v_before.escalated_enforcement_id IS NOT NULL THEN
    RAISE EXCEPTION 'BREACH_ALREADY_ESCALATED: this breach is already escalated to enforcement' USING ERRCODE='55000'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.enforcement_actions e WHERE e.id = _enforcement_id AND e.entity_id = v_before.entity_id) THEN
    RAISE EXCEPTION 'the enforcement case does not belong to the institution of this breach' USING ERRCODE='22023'; END IF;
  PERFORM set_config('app.breach_escalation_link', 'on', true);
  UPDATE public.return_threshold_breaches b
  SET escalated_enforcement_id = _enforcement_id, escalated_at = now(), escalated_by = auth.uid()
  WHERE b.id = _breach_id RETURNING * INTO v_after;
  PERFORM set_config('app.breach_escalation_link', 'off', true);
  PERFORM public.prudential_audit_event('return_breach_escalated','return_threshold_breach',_breach_id,
    to_jsonb(v_before), to_jsonb(v_after),
    jsonb_build_object('entity_id',v_before.entity_id,'enforcement_id',_enforcement_id,
                       'return_filing_id',v_before.return_filing_id), _reason, 'WORKFLOW_TRANSITION');
  RETURN v_after;
END; $function$;

CREATE OR REPLACE FUNCTION public.supervisory_breach_issue_enforcement(_entity_id uuid, _breach_ids uuid[], _enforcement_type text, _rationale text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid(); _case_id uuid; _summary text; _b uuid;
BEGIN
  PERFORM public.enforce_permission('prudential_supervision','initiate_supervisory_action');
  PERFORM public.enforce_permission('enforcement_management','create');
  IF _rationale IS NULL OR length(btrim(_rationale)) < 10 THEN
    RAISE EXCEPTION 'rationale must be at least 10 characters' USING ERRCODE='22023';
  END IF;
  IF _breach_ids IS NULL OR array_length(_breach_ids,1) IS NULL THEN
    RAISE EXCEPTION 'at least one breach must be cited' USING ERRCODE='22023';
  END IF;
  -- Lock the cited breaches so one breach can never open two cases.
  PERFORM 1 FROM public.return_threshold_breaches WHERE id = ANY(_breach_ids) ORDER BY id FOR UPDATE;
  IF EXISTS (SELECT 1 FROM public.return_threshold_breaches
              WHERE id = ANY(_breach_ids) AND entity_id IS DISTINCT FROM _entity_id) THEN
    RAISE EXCEPTION 'a cited breach belongs to another institution' USING ERRCODE='22023';
  END IF;
  IF EXISTS (SELECT 1 FROM public.return_threshold_breaches
              WHERE id = ANY(_breach_ids) AND escalated_enforcement_id IS NOT NULL) THEN
    RAISE EXCEPTION 'BREACH_ALREADY_ESCALATED: a cited breach is already escalated to enforcement' USING ERRCODE='55000';
  END IF;
  SELECT string_agg(metric_key || ' ' || COALESCE(comparator,'') || ' ' ||
                    COALESCE(threshold_value::text,'') || ' (actual ' || COALESCE(value::text,'n/a') || ')', '; ')
    INTO _summary
    FROM public.return_threshold_breaches WHERE id = ANY(_breach_ids);
  IF _summary IS NULL THEN RAISE EXCEPTION 'cited breaches not found' USING ERRCODE='22023'; END IF;
  INSERT INTO public.enforcement_actions (entity_id, enforcement_type, description, findings,
    opened_by, source_type, source_reference_id, status)
  VALUES (_entity_id, COALESCE(NULLIF(_enforcement_type,''),'warning'), btrim(_rationale),
          _summary, _uid, 'return_threshold_breach', _breach_ids[1], 'open')
  RETURNING id INTO _case_id;
  INSERT INTO public.enforcement_case_events (case_id, event_type, actor_id, note, detail)
  VALUES (_case_id,'opened_from_threshold_breach',_uid,btrim(_rationale),
          jsonb_build_object('breach_ids',to_jsonb(_breach_ids)));
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, metadata)
  VALUES (_uid,'supervision.breach.enforcement_issued','enforcement_action',_case_id,
          jsonb_build_object('entity_id',_entity_id,'breach_ids',to_jsonb(_breach_ids),
                             'justification',btrim(_rationale)));
  -- The case and the link on each cited breach are recorded together or not at all.
  FOREACH _b IN ARRAY _breach_ids LOOP
    PERFORM public.prudential_breach_link_enforcement(_b, _case_id, btrim(_rationale));
  END LOOP;
  RETURN jsonb_build_object('enforcement_case_id',_case_id);
END; $function$;