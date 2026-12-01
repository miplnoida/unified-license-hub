-- E3-N8 (1 Dec 2026): a notice raised from a signed-out page (Fit & Proper questionnaire submission) carried only a QA e-mail address
-- and a QA individual, so it was not stamped as QA-originated and 20 staff e-mails were sent. Additive: also treat a payload that carries a
-- QA e-mail address, or a Fit & Proper individual whose address is a QA address, as QA-originated. Nothing else changes.
CREATE OR REPLACE FUNCTION public.trg_notification_queue_qa_origin()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_ids uuid[] := ARRAY[]::uuid[];
  v_qa boolean := false;
  v_qa_regulator constant uuid := '7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece';
BEGIN
  IF TG_OP = 'UPDATE' THEN NEW.qa_origin := OLD.qa_origin; RETURN NEW; END IF;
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
  NEW.qa_origin := coalesce(v_qa, false);
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  NEW.qa_origin := false; RETURN NEW;
END $function$;
