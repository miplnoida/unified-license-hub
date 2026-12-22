-- An institution submitting its answer to a complaint information request was refused ("complaint_management.view"),
-- because the automatic readiness re-check ran the staff-only readiness reader as the institution user.
-- The re-check now uses an internal reader (no client execute rights); the staff reader keeps its guard.
CREATE OR REPLACE FUNCTION public.complaint_investigation_readiness_internal(_complaint_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE c public.complaints; g jsonb; v_blockers text[] := '{}'; p public.complaint_investigation_plans;
        v_alleg int; v_unassessed int; v_open_rfi int; v_open_rep int; v_tasks int;
BEGIN
  SELECT * INTO c FROM public.complaints WHERE id=_complaint_id;
  g := public.complaint_investigation_gate(_complaint_id);
  IF NOT (g->>'ok')::boolean THEN
    v_blockers := v_blockers || ARRAY(SELECT jsonb_array_elements_text(g->'blockers'));
  END IF;
  IF c.status <> 'under_investigation' THEN
    v_blockers := v_blockers || ARRAY['The investigation has not been opened'];
  END IF;
  SELECT * INTO p FROM public.complaint_investigation_plans WHERE complaint_id=_complaint_id AND is_current;
  IF p.id IS NULL THEN v_blockers := v_blockers || ARRAY['No current investigation plan exists'];
  ELSIF p.status = 'DRAFT' THEN v_blockers := v_blockers || ARRAY['The investigation plan is still in draft'];
  END IF;

  SELECT count(*) FILTER (WHERE jurisdiction_scope <> 'OUT_OF_SCOPE'),
         count(*) FILTER (WHERE jurisdiction_scope <> 'OUT_OF_SCOPE' AND assessment_outcome IS NULL)
    INTO v_alleg, v_unassessed
    FROM public.complaint_allegations WHERE complaint_id=_complaint_id;
  IF coalesce(v_alleg,0) = 0 THEN
    v_blockers := v_blockers || ARRAY['No allegations have been recorded'];
  ELSIF coalesce(v_unassessed,0) > 0 THEN
    v_blockers := v_blockers || ARRAY[v_unassessed::text || ' allegation(s) still await an assessment outcome'];
  END IF;

  SELECT count(*) INTO v_open_rfi FROM public.complaint_rfis
   WHERE complaint_id=_complaint_id AND status NOT IN ('closed','cancelled');
  IF coalesce(v_open_rfi,0) > 0 THEN
    v_blockers := v_blockers || ARRAY[v_open_rfi::text || ' information request(s) remain open']; END IF;

  SELECT count(*) INTO v_open_rep FROM public.complaint_representations
   WHERE complaint_id=_complaint_id AND status NOT IN ('CLOSED','WITHDRAWN','ACCEPTED_FOR_CONSIDERATION');
  IF coalesce(v_open_rep,0) > 0 THEN
    v_blockers := v_blockers || ARRAY[v_open_rep::text || ' representation window(s) remain open']; END IF;

  SELECT count(*) INTO v_tasks FROM public.complaint_investigation_tasks
   WHERE complaint_id=_complaint_id AND is_mandatory AND coalesce(status,'') NOT IN ('COMPLETED','CANCELLED','completed');
  IF coalesce(v_tasks,0) > 0 THEN
    v_blockers := v_blockers || ARRAY[v_tasks::text || ' mandatory work item(s) are incomplete']; END IF;

  RETURN jsonb_build_object(
    'complaint_id', _complaint_id,
    'readiness', CASE WHEN array_length(v_blockers,1) IS NULL THEN 'READY_FOR_OUTCOME_REVIEW' ELSE 'NOT_READY' END,
    'blockers', to_jsonb(v_blockers),
    'allegations_in_scope', coalesce(v_alleg,0),
    'allegations_awaiting_assessment', coalesce(v_unassessed,0),
    'open_information_requests', coalesce(v_open_rfi,0),
    'open_representation_windows', coalesce(v_open_rep,0),
    'incomplete_mandatory_tasks', coalesce(v_tasks,0));
END; $function$

;

REVOKE ALL ON FUNCTION public.complaint_investigation_readiness_internal(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.complaint_investigation_readiness_internal(uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.complaint_investigation_readiness(_complaint_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.mc03_guard(_complaint_id,'view');
  RETURN public.complaint_investigation_readiness_internal(_complaint_id);
END $function$;

CREATE OR REPLACE FUNCTION public.mc_complaint_readiness_sync(_complaint_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE r jsonb;
BEGIN
  r := public.complaint_investigation_readiness_internal(_complaint_id);
  IF r->>'readiness' = 'READY_FOR_OUTCOME_REVIEW' THEN
    RETURN public.mc_complaint_workflow_sync(_complaint_id,'complaint.investigation.ready_for_outcome_review');
  END IF;
  RETURN jsonb_build_object('synced',false,'reason','not_ready','blockers',r->'blockers');
END $function$

;

-- The re-check is run by the system trigger only; it is no longer callable by signed-in users.
REVOKE ALL ON FUNCTION public.mc_complaint_readiness_sync(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.mc_complaint_readiness_sync(uuid) TO service_role;
