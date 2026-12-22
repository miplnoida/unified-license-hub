-- Module 04 (T04-06-A): a rejection taken in the review workflow sent the applicant no in-app notice
-- (approval and withdrawal did). The notice is now raised from the recorded rejection itself, at the
-- end of the same transaction, and is skipped when the older rejection routine already raised one.
CREATE OR REPLACE FUNCTION public.trg_application_rejection_notice()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  v_app record;
  v_reason text := NULLIF(btrim(COALESCE(NEW.comments, '')), '');
BEGIN
  IF lower(COALESCE(NEW.action_type, NEW.action, '')) NOT IN ('reject', 'rejected') OR NEW.application_id IS NULL THEN
    RETURN NULL;
  END IF;
  SELECT a.id, a.applicant_id, a.application_number, a.status
    INTO v_app FROM public.applications a WHERE a.id = NEW.application_id;
  IF v_app.id IS NULL OR v_app.applicant_id IS NULL OR v_app.status <> 'rejected' THEN
    RETURN NULL;
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.notifications n
     WHERE n.user_id = v_app.applicant_id
       AND n.entity_type = 'application'
       AND n.entity_id = v_app.id::text
       AND (n.title LIKE 'Application Rejected:%' OR n.title LIKE 'Determination issued%')
       AND n.created_at >= NEW.created_at - interval '1 minute'
  ) THEN
    RETURN NULL;
  END IF;
  PERFORM public.create_notification(
    v_app.applicant_id,
    'Determination issued | ' || COALESCE(v_app.application_number, ''),
    'A determination has been issued on application ' || COALESCE(v_app.application_number, '')
      || ': the application has not been approved.'
      || CASE WHEN v_reason IS NOT NULL THEN ' Reasons recorded by the Authority: ' || v_reason ELSE '' END
      || ' Open the application to read the decision and the period within which an appeal may be lodged.',
    'error', 'application', v_app.id::text);
  RETURN NULL;
END;
$function$;

REVOKE ALL ON FUNCTION public.trg_application_rejection_notice() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_application_rejection_notice ON public.approval_actions;
CREATE CONSTRAINT TRIGGER trg_application_rejection_notice
  AFTER INSERT ON public.approval_actions
  DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW EXECUTE FUNCTION public.trg_application_rejection_notice();
