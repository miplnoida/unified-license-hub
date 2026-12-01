-- E4-B1 B1 (DEF-E3-75): three notification origin states. Additive; no existing row is changed.
ALTER TABLE public.notification_event_queue
  ADD COLUMN IF NOT EXISTS qa_origin_state text,
  ADD COLUMN IF NOT EXISTS qa_origin_reason text;

ALTER TABLE public.notification_event_queue
  ADD CONSTRAINT notification_event_queue_qa_origin_state_chk
  CHECK (qa_origin_state IS NULL OR qa_origin_state IN ('genuine','qa','unknown'));

COMMENT ON COLUMN public.notification_event_queue.qa_origin_state IS
  'Server-stamped origin: genuine | qa | unknown. NULL = row created before E4-B1 (read qa_origin). unknown is held for external email.';

CREATE OR REPLACE FUNCTION public.trg_notification_queue_qa_origin()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_ids uuid[] := ARRAY[]::uuid[];
  v_qa boolean;
  v_qa_regulator constant uuid := '7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece';
BEGIN
  -- Origin is stamped once at creation and never changed afterwards; caller values are ignored.
  IF TG_OP = 'UPDATE' THEN
    NEW.qa_origin := OLD.qa_origin;
    NEW.qa_origin_state := OLD.qa_origin_state;
    NEW.qa_origin_reason := OLD.qa_origin_reason;
    RETURN NEW;
  END IF;
  BEGIN
    IF NEW.entity_id IS NOT NULL THEN v_ids := v_ids || NEW.entity_id; END IF;
    IF auth.uid() IS NOT NULL THEN v_ids := v_ids || auth.uid(); END IF;
    SELECT v_ids || coalesce(array_agg(v::uuid), ARRAY[]::uuid[]) INTO v_ids
      FROM jsonb_each_text(CASE WHEN jsonb_typeof(NEW.payload)='object' THEN NEW.payload ELSE '{}'::jsonb END) AS e(k, v)
     WHERE v ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$';
    v_qa := v_qa_regulator = ANY(v_ids)
         OR EXISTS (SELECT 1 FROM public.qa_identity_registry r WHERE r.user_id = ANY(v_ids))
         OR EXISTS (SELECT 1 FROM jsonb_each_text(CASE WHEN jsonb_typeof(NEW.payload)='object' THEN NEW.payload ELSE '{}'::jsonb END) AS pe(k, v)
                     WHERE public.qa_identity_email_match(pe.v))
         OR EXISTS (SELECT 1 FROM public.fp_individuals fi WHERE fi.id = ANY(v_ids) AND public.qa_identity_email_match(fi.email))
         OR EXISTS (SELECT 1 FROM public.applications a WHERE a.id = ANY(v_ids)
                     AND (a.regulator_id = v_qa_regulator OR a.applicant_id IN (SELECT user_id FROM public.qa_identity_registry)))
         OR EXISTS (SELECT 1 FROM public.complaints c WHERE c.id = ANY(v_ids)
                     AND (c.regulator_id = v_qa_regulator OR public.qa_identity_email_match(c.email)
                          OR c.internal_created_by IN (SELECT user_id FROM public.qa_identity_registry)));
    IF v_qa IS NULL THEN
      -- Classification produced no answer: hold external email, never treat as genuine.
      NEW.qa_origin := true;
      NEW.qa_origin_state := 'unknown';
      NEW.qa_origin_reason := 'classification_returned_no_result';
    ELSIF v_qa THEN
      NEW.qa_origin := true;
      NEW.qa_origin_state := 'qa';
      NEW.qa_origin_reason := 'test_marker_found';
    ELSE
      NEW.qa_origin := false;
      NEW.qa_origin_state := 'genuine';
      NEW.qa_origin_reason := 'classified_no_test_marker';
    END IF;
  EXCEPTION WHEN OTHERS THEN
    -- Classification failed: hold external email and record why.
    NEW.qa_origin := true;
    NEW.qa_origin_state := 'unknown';
    NEW.qa_origin_reason := 'classification_error: ' || SQLSTATE;
  END;
  RETURN NEW;
END $function$;
