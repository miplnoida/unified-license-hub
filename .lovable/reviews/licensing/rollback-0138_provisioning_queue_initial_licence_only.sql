-- Restores the trigger function exactly as it was before 0138.
CREATE OR REPLACE FUNCTION public.trg_applications_enqueue_provisioning()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.status = 'approved' AND (OLD.status IS DISTINCT FROM NEW.status) THEN
    PERFORM public.licensing_provisioning_enqueue(NEW.id);
  END IF;
  RETURN NEW;
END $function$;
