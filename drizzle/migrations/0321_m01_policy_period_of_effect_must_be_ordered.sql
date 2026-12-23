CREATE OR REPLACE FUNCTION public.supervisory_policy_component_period_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.effective_from IS NOT NULL AND NEW.effective_to IS NOT NULL
     AND NEW.effective_to < NEW.effective_from
     AND (TG_OP = 'INSERT'
          OR NEW.effective_from IS DISTINCT FROM OLD.effective_from
          OR NEW.effective_to IS DISTINCT FROM OLD.effective_to) THEN
    RAISE EXCEPTION 'validation_error: the "applies until" date cannot be earlier than the "applies from" date'
      USING ERRCODE = '22023';
  END IF;
  RETURN NEW;
END $function$;

DROP TRIGGER IF EXISTS trg_supervisory_policy_component_period_guard ON public.supervisory_policy_component;
CREATE TRIGGER trg_supervisory_policy_component_period_guard
  BEFORE INSERT OR UPDATE OF effective_from, effective_to ON public.supervisory_policy_component
  FOR EACH ROW EXECUTE FUNCTION public.supervisory_policy_component_period_guard();