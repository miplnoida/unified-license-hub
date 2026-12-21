-- Institution notices (owner decision 2026-12-21): suspension, reinstatement, appeal determination,
-- portal-user request decision. Raised from the records themselves, so every decision route is covered.

CREATE OR REPLACE FUNCTION public.trg_license_decision_institution_notice()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE l record; v_name text;
BEGIN
  IF NEW.decision NOT IN ('suspend','reinstate') THEN RETURN NEW; END IF;
  SELECT license_number, holder_id INTO l FROM public.licenses WHERE id = NEW.license_id;
  SELECT name INTO v_name FROM public.licensees WHERE id = NEW.entity_id;
  PERFORM public.notification_enqueue_event(
    CASE NEW.decision WHEN 'suspend' THEN 'license.suspended' ELSE 'license.reinstated' END,
    'license', NEW.license_id,
    jsonb_build_object(
      'license_id', NEW.license_id, 'license_number', l.license_number, 'holder_user_id', l.holder_id,
      'licensee_id', NEW.entity_id, 'entity_id', NEW.entity_id, 'entity_name', v_name,
      'reason', NEW.rationale, 'effective_date', NEW.effective_date,
      'decision_reference', NEW.decision_reference,
      'cta_url', '/licenses/' || NEW.license_id, 'cta_label', 'Open licence'),
    NEW.id::text);
  RETURN NEW;
END $function$;

DROP TRIGGER IF EXISTS trg_license_decision_institution_notice ON public.license_decisions;
CREATE TRIGGER trg_license_decision_institution_notice
  AFTER INSERT ON public.license_decisions
  FOR EACH ROW EXECUTE FUNCTION public.trg_license_decision_institution_notice();

CREATE OR REPLACE FUNCTION public.trg_license_decision_appeal_determined_notice()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE l record; v_name text;
BEGIN
  IF NEW.status = 'determined' AND OLD.status IS DISTINCT FROM 'determined' THEN
    SELECT license_number, holder_id INTO l FROM public.licenses WHERE id = NEW.license_id;
    SELECT name INTO v_name FROM public.licensees WHERE id = NEW.entity_id;
    PERFORM public.notification_enqueue_event(
      'license.decision_appeal_determined', 'license_decision_appeal', NEW.id,
      jsonb_build_object(
        'appeal_reference', NEW.appeal_reference, 'outcome', replace(coalesce(NEW.outcome, ''), '_', ' '),
        'outcome_rationale', NEW.outcome_rationale,
        'license_id', NEW.license_id, 'license_number', l.license_number, 'holder_user_id', l.holder_id,
        'licensee_id', NEW.entity_id, 'entity_id', NEW.entity_id, 'entity_name', v_name,
        'cta_url', '/licenses/' || NEW.license_id, 'cta_label', 'Open licence'),
      'determined');
  END IF;
  RETURN NEW;
END $function$;

DROP TRIGGER IF EXISTS trg_license_decision_appeal_determined_notice ON public.license_decision_appeals;
CREATE TRIGGER trg_license_decision_appeal_determined_notice
  AFTER UPDATE OF status ON public.license_decision_appeals
  FOR EACH ROW EXECUTE FUNCTION public.trg_license_decision_appeal_determined_notice();

CREATE OR REPLACE FUNCTION public.trg_entity_access_request_decided_notice()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE v_name text; v_subject text;
BEGIN
  IF OLD.status = 'UNDER_REVIEW' AND NEW.status IN ('APPROVED','APPROVED_PENDING_PROVISIONING','REJECTED') THEN
    SELECT name INTO v_name FROM public.licensees WHERE id = NEW.entity_id;
    v_subject := coalesce(nullif(btrim(NEW.subject_full_name), ''),
      (SELECT p.full_name FROM public.entity_user_memberships m JOIN public.profiles p ON p.id = m.user_id
        WHERE m.id = NEW.target_membership_id), 'the named user');
    PERFORM public.notification_enqueue_event(
      'entity.access_request_decided', 'entity_access_request', NEW.id,
      jsonb_build_object(
        'request_reference', NEW.reference,
        'request_type_label', CASE NEW.request_type WHEN 'ADD_USER' THEN 'add a user' WHEN 'CHANGE_ROLE' THEN 'change a user''s role'
                                   WHEN 'REMOVE_USER' THEN 'remove a user' ELSE 'change the Primary User' END,
        'outcome_label', CASE NEW.status WHEN 'REJECTED' THEN 'rejected'
                              WHEN 'APPROVED_PENDING_PROVISIONING' THEN 'approved; the regulator will now create the account'
                              ELSE 'approved' END,
        'subject_name', v_subject, 'decision_notes', NEW.decision_notes,
        'submitted_by', NEW.submitted_by,
        'licensee_id', NEW.entity_id, 'entity_id', NEW.entity_id, 'entity_name', v_name,
        'cta_url', '/entity/profile', 'cta_label', 'Open My Institution'),
      'decided');
  END IF;
  RETURN NEW;
END $function$;

DROP TRIGGER IF EXISTS trg_entity_access_request_decided_notice ON public.entity_user_access_requests;
CREATE TRIGGER trg_entity_access_request_decided_notice
  AFTER UPDATE OF status ON public.entity_user_access_requests
  FOR EACH ROW EXECUTE FUNCTION public.trg_entity_access_request_decided_notice();

REVOKE ALL ON FUNCTION public.trg_license_decision_institution_notice() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.trg_license_decision_appeal_determined_notice() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.trg_entity_access_request_decided_notice() FROM PUBLIC, anon, authenticated;