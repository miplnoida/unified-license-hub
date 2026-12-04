-- PREPARED, NOT APPLIED. Package v13, item P03. Apply only after the owner's approval.
-- A document owner who is not staff cannot set the verification or acceptance outcome of their own document. They may leave it unchanged or send it back to pending.
-- Rollback: DROP TRIGGER trg_document_groups_owner_review_fields ON public.document_groups; DROP FUNCTION public.tg_document_groups_owner_review_fields(); (reopens the finding).

CREATE OR REPLACE FUNCTION public.tg_document_groups_owner_review_fields()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $fn$
DECLARE v_uid uuid := auth.uid();
BEGIN
  -- Backend jobs (no signed-in person) and staff are not restricted here.
  IF v_uid IS NULL OR public.is_doc_staff(v_uid) THEN
    RETURN NEW;
  END IF;
  IF TG_OP = 'INSERT' THEN
    IF COALESCE(NEW.verification_status, 'not_required') NOT IN ('not_required', 'pending')
       OR COALESCE(NEW.acceptance_status, 'not_required') NOT IN ('not_required', 'pending') THEN
      RAISE EXCEPTION 'DOCUMENT_REVIEW_OUTCOME_STAFF_ONLY' USING ERRCODE = '42501';
    END IF;
  ELSE
    IF NEW.verification_status IS DISTINCT FROM OLD.verification_status
       AND COALESCE(NEW.verification_status, '') <> 'pending' THEN
      RAISE EXCEPTION 'DOCUMENT_REVIEW_OUTCOME_STAFF_ONLY' USING ERRCODE = '42501';
    END IF;
    IF NEW.acceptance_status IS DISTINCT FROM OLD.acceptance_status
       AND COALESCE(NEW.acceptance_status, '') <> 'pending' THEN
      RAISE EXCEPTION 'DOCUMENT_REVIEW_OUTCOME_STAFF_ONLY' USING ERRCODE = '42501';
    END IF;
  END IF;
  RETURN NEW;
END $fn$;

REVOKE EXECUTE ON FUNCTION public.tg_document_groups_owner_review_fields() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_document_groups_owner_review_fields ON public.document_groups;
CREATE TRIGGER trg_document_groups_owner_review_fields
  BEFORE INSERT OR UPDATE OF verification_status, acceptance_status ON public.document_groups
  FOR EACH ROW EXECUTE FUNCTION public.tg_document_groups_owner_review_fields();
