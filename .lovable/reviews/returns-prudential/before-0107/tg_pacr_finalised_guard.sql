CREATE OR REPLACE FUNCTION public.tg_pacr_finalised_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
DECLARE v_status text;
BEGIN
  SELECT status INTO v_status FROM public.prudential_assessments
   WHERE id = COALESCE(NEW.assessment_id, OLD.assessment_id);
  IF v_status IN ('approved','closed') THEN
    RAISE EXCEPTION 'component ratings of a finalised assessment are immutable';
  END IF;
  RETURN COALESCE(NEW, OLD);
END $function$
;
