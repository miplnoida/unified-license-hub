-- A jurisdiction decision is recorded only by the decision command, which requires the
-- decide jurisdiction permission.

-- The table's write rule accepted anyone with the complaint edit permission, so an officer
-- could set a decided outcome directly and step around the decision command and its checks.
-- A trigger now refuses a direct write that carries a decision unless the caller holds the
-- decide jurisdiction permission. The decision command itself already requires it, so it
-- keeps working unchanged.

SET search_path = '';

CREATE OR REPLACE FUNCTION public.complaint_jurisdiction_decision_guard()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  -- Server routines and service-role callers carry no browser session; they are the
  -- trusted path and are left alone.
  IF v_uid IS NULL THEN
    RETURN NEW;
  END IF;

  IF public.is_super_admin(v_uid) THEN
    RETURN NEW;
  END IF;

  IF (TG_OP = 'INSERT' AND (NEW.status = 'DECIDED' OR NEW.decision_outcome IS NOT NULL))
     OR (TG_OP = 'UPDATE' AND (
           NEW.status IS DISTINCT FROM OLD.status
        OR NEW.decision_outcome IS DISTINCT FROM OLD.decision_outcome
        OR NEW.decision_date IS DISTINCT FROM OLD.decision_date
        OR NEW.decision_by IS DISTINCT FROM OLD.decision_by
        OR NEW.legal_basis IS DISTINCT FROM OLD.legal_basis
        OR NEW.policy_basis IS DISTINCT FROM OLD.policy_basis
        OR NEW.partial_scope_summary IS DISTINCT FROM OLD.partial_scope_summary
        OR NEW.outside_scope_summary IS DISTINCT FROM OLD.outside_scope_summary
        OR NEW.referred_to IS DISTINCT FROM OLD.referred_to
        OR NEW.reopened_at IS DISTINCT FROM OLD.reopened_at
        OR NEW.reopened_by IS DISTINCT FROM OLD.reopened_by
        OR NEW.reopen_reason IS DISTINCT FROM OLD.reopen_reason
     )) THEN
    IF NOT public.has_complaint_perm(v_uid, 'decide_jurisdiction') THEN
      RAISE EXCEPTION 'A jurisdiction decision requires the decide jurisdiction permission'
        USING ERRCODE = '42501';
    END IF;
  END IF;

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_complaint_jurisdiction_decision_guard
  ON public.complaint_jurisdiction_assessments;

CREATE TRIGGER trg_complaint_jurisdiction_decision_guard
  BEFORE INSERT OR UPDATE ON public.complaint_jurisdiction_assessments
  FOR EACH ROW EXECUTE FUNCTION public.complaint_jurisdiction_decision_guard();
