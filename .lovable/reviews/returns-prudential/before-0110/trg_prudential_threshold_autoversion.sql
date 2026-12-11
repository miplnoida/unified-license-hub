CREATE OR REPLACE FUNCTION public.trg_prudential_threshold_autoversion()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _next integer;
BEGIN
  UPDATE public.prudential_threshold_versions
     SET effective_to = GREATEST(current_date - 1, effective_from)
   WHERE threshold_id = NEW.id AND effective_to IS NULL;

  SELECT COALESCE(MAX(version),0)+1 INTO _next
    FROM public.prudential_threshold_versions WHERE threshold_id = NEW.id;

  INSERT INTO public.prudential_threshold_versions(
    threshold_id, version, warn_value, breach_value, upper_value, comparator, unit, effective_from, published_by)
  VALUES (NEW.id, _next, NEW.warn_value, NEW.breach_value, NEW.upper_value, NEW.comparator, NEW.unit,
          COALESCE(NEW.effective_from, current_date), auth.uid());

  UPDATE public.prudential_thresholds SET current_version = _next WHERE id = NEW.id;
  RETURN NULL;
END $function$

