-- Module 04 (T04-07): the analyst's decision on an AI assessment is checked and recorded by the server.
--   * signed-in users cannot edit the AI output itself (only backend services write it)
--   * a decision needs a completed assessment, a known value, and a justification to override or escalate
--   * who decided and when are stamped by the server, never taken from the browser
--   * every decision, routing decision and clearing is written to the audit trail by the server

CREATE OR REPLACE FUNCTION public.trg_application_ai_assessment_decision_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_user_columns text[] := ARRAY[
    'status','error_message','updated_at',
    'analyst_decision','analyst_decision_action','analyst_justification','analyst_decision_by','analyst_decision_at',
    'routing_decision','routing_decision_reason','routing_decision_by','routing_decision_at',
    'proposed_routing_step_id','proposed_routing_rationale'
  ];
BEGIN
  -- Backend services (no signed-in user) prepare the AI output; these rules are for people.
  IF v_uid IS NULL THEN
    RETURN NEW;
  END IF;

  IF (to_jsonb(NEW) - v_user_columns) IS DISTINCT FROM (to_jsonb(OLD) - v_user_columns) THEN
    RAISE EXCEPTION 'AI_ASSESSMENT_READ_ONLY: The AI assessment itself cannot be edited. Record your decision on it instead.'
      USING ERRCODE = '42501';
  END IF;

  IF NEW.status IS DISTINCT FROM OLD.status
     AND NOT (OLD.status = 'pending' AND NEW.status = 'failed') THEN
    RAISE EXCEPTION 'AI_ASSESSMENT_READ_ONLY: The status of an AI assessment is set by the system.'
      USING ERRCODE = '42501';
  END IF;

  IF NEW.analyst_decision IS DISTINCT FROM OLD.analyst_decision
     OR NEW.analyst_justification IS DISTINCT FROM OLD.analyst_justification
     OR NEW.analyst_decision_action IS DISTINCT FROM OLD.analyst_decision_action
     OR NEW.analyst_decision_by IS DISTINCT FROM OLD.analyst_decision_by
     OR NEW.analyst_decision_at IS DISTINCT FROM OLD.analyst_decision_at THEN
    IF NEW.analyst_decision IS NULL THEN
      NEW.analyst_decision_action := NULL;
      NEW.analyst_justification := NULL;
      NEW.analyst_decision_by := NULL;
      NEW.analyst_decision_at := NULL;
    ELSE
      IF OLD.status IS DISTINCT FROM 'completed' THEN
        RAISE EXCEPTION 'AI_ASSESSMENT_NOT_READY: A decision can be recorded only once the AI assessment is complete.'
          USING ERRCODE = '22023';
      END IF;
      IF NEW.analyst_decision NOT IN ('accepted','overridden','escalated') THEN
        RAISE EXCEPTION 'AI_DECISION_INVALID: The decision must be Accept, Override or Escalate.'
          USING ERRCODE = '22023';
      END IF;
      IF NEW.analyst_decision IN ('overridden','escalated')
         AND length(btrim(COALESCE(NEW.analyst_justification, ''))) < 10 THEN
        RAISE EXCEPTION 'AI_DECISION_JUSTIFICATION_REQUIRED: A justification of at least 10 characters is required to override or escalate.'
          USING ERRCODE = '22023';
      END IF;
      NEW.analyst_justification := NULLIF(btrim(COALESCE(NEW.analyst_justification, '')), '');
      NEW.analyst_decision_action := to_jsonb(OLD)->'routing_recommendation'->>'recommended_action';
      NEW.analyst_decision_by := v_uid;
      NEW.analyst_decision_at := now();
    END IF;
  END IF;

  IF NEW.routing_decision IS DISTINCT FROM OLD.routing_decision
     OR NEW.routing_decision_reason IS DISTINCT FROM OLD.routing_decision_reason
     OR NEW.routing_decision_by IS DISTINCT FROM OLD.routing_decision_by
     OR NEW.routing_decision_at IS DISTINCT FROM OLD.routing_decision_at THEN
    IF NEW.routing_decision IS NULL THEN
      NEW.routing_decision_reason := NULL;
      NEW.routing_decision_by := NULL;
      NEW.routing_decision_at := NULL;
    ELSE
      IF OLD.status IS DISTINCT FROM 'completed' THEN
        RAISE EXCEPTION 'AI_ASSESSMENT_NOT_READY: A decision can be recorded only once the AI assessment is complete.'
          USING ERRCODE = '22023';
      END IF;
      IF NEW.routing_decision NOT IN ('accepted','overridden') THEN
        RAISE EXCEPTION 'AI_DECISION_INVALID: The routing decision must be Accept or Override.'
          USING ERRCODE = '22023';
      END IF;
      IF NEW.routing_decision = 'overridden'
         AND length(btrim(COALESCE(NEW.routing_decision_reason, ''))) < 10 THEN
        RAISE EXCEPTION 'AI_DECISION_JUSTIFICATION_REQUIRED: A reason of at least 10 characters is required to override the routing recommendation.'
          USING ERRCODE = '22023';
      END IF;
      NEW.routing_decision_by := v_uid;
      NEW.routing_decision_at := now();
    END IF;
  END IF;

  RETURN NEW;
END $function$;

CREATE OR REPLACE FUNCTION public.trg_application_ai_assessment_decision_audit()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_entity_type text;
BEGIN
  IF v_uid IS NULL THEN
    RETURN NEW;
  END IF;
  IF NEW.analyst_decision IS NOT DISTINCT FROM OLD.analyst_decision
     AND NEW.routing_decision IS NOT DISTINCT FROM OLD.routing_decision THEN
    RETURN NEW;
  END IF;

  -- Same record label as the application's other audit entries, so it shows in the same history.
  SELECT al.entity_type INTO v_entity_type
    FROM public.audit_logs al
   WHERE al.entity_id = NEW.application_id::text
     AND al.action IN ('application.submitted','application.created')
   ORDER BY al.created_at DESC
   LIMIT 1;
  v_entity_type := COALESCE(v_entity_type, 'application');

  IF NEW.analyst_decision IS DISTINCT FROM OLD.analyst_decision THEN
    INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value, metadata)
    VALUES (
      v_uid,
      CASE WHEN NEW.analyst_decision IS NULL THEN 'application.ai_assessment_decision_cleared'
           ELSE 'application.ai_assessment_' || NEW.analyst_decision END,
      v_entity_type,
      NEW.application_id::text,
      jsonb_build_object('decision', OLD.analyst_decision, 'justification', OLD.analyst_justification,
                         'decided_by', OLD.analyst_decision_by, 'decided_at', OLD.analyst_decision_at),
      jsonb_build_object('decision', NEW.analyst_decision, 'justification', NEW.analyst_justification,
                         'ai_recommended_action', NEW.analyst_decision_action,
                         'ai_confidence', NEW.confidence_score, 'model', NEW.model_name),
      jsonb_build_object('assessment_id', NEW.id, 'source', 'server')
    );
  END IF;

  IF NEW.routing_decision IS DISTINCT FROM OLD.routing_decision THEN
    INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value, metadata)
    VALUES (
      v_uid,
      CASE WHEN NEW.routing_decision IS NULL THEN 'application.ai_routing_decision_cleared'
           ELSE 'application.ai_routing_' || NEW.routing_decision END,
      v_entity_type,
      NEW.application_id::text,
      jsonb_build_object('decision', OLD.routing_decision, 'reason', OLD.routing_decision_reason),
      jsonb_build_object('decision', NEW.routing_decision, 'reason', NEW.routing_decision_reason,
                         'ai_recommended_action', to_jsonb(NEW)->'routing_recommendation'->>'recommended_action'),
      jsonb_build_object('assessment_id', NEW.id, 'source', 'server')
    );
  END IF;

  RETURN NEW;
END $function$;

REVOKE ALL ON FUNCTION public.trg_application_ai_assessment_decision_guard() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.trg_application_ai_assessment_decision_audit() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_application_ai_assessment_decision_guard ON public.application_ai_assessments;
CREATE TRIGGER trg_application_ai_assessment_decision_guard
  BEFORE UPDATE ON public.application_ai_assessments
  FOR EACH ROW EXECUTE FUNCTION public.trg_application_ai_assessment_decision_guard();

DROP TRIGGER IF EXISTS trg_application_ai_assessment_decision_audit ON public.application_ai_assessments;
CREATE TRIGGER trg_application_ai_assessment_decision_audit
  AFTER UPDATE ON public.application_ai_assessments
  FOR EACH ROW EXECUTE FUNCTION public.trg_application_ai_assessment_decision_audit();