-- DEF-E3-91: approving a renewal or other post-licence request queued the
-- background "issue licence" tasks (portal access, licence certificate). Such a
-- request updates an existing licence and issues none, so the tasks could only
-- fail and retry. They are now queued for an initial licence application only.
CREATE OR REPLACE FUNCTION public.trg_applications_enqueue_provisioning()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.status = 'approved' AND (OLD.status IS DISTINCT FROM NEW.status)
     AND public.application_is_initial_licence(NEW.id) THEN
    PERFORM public.licensing_provisioning_enqueue(NEW.id);
  END IF;
  RETURN NEW;
END $function$;
