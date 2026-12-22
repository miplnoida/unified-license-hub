-- A closed or cancelled thematic review is read-only: no new or changed evidence, findings or required actions.
CREATE OR REPLACE FUNCTION public.thematic_review_closed_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE _rid uuid; _status text;
BEGIN
  IF auth.uid() IS NULL THEN RETURN COALESCE(NEW, OLD); END IF;
  IF TG_OP = 'DELETE' THEN _rid := OLD.review_id; ELSE _rid := NEW.review_id; END IF;
  SELECT status INTO _status FROM public.thematic_reviews WHERE id = _rid;
  IF _status IN ('closed','cancelled') THEN
    RAISE EXCEPTION 'review_closed: this thematic review is % and can no longer be changed', _status USING ERRCODE='22023';
  END IF;
  RETURN COALESCE(NEW, OLD);
END $$;
DROP TRIGGER IF EXISTS trg_thematic_findings_closed_guard ON public.thematic_review_findings;
CREATE TRIGGER trg_thematic_findings_closed_guard BEFORE INSERT OR UPDATE OR DELETE ON public.thematic_review_findings
FOR EACH ROW EXECUTE FUNCTION public.thematic_review_closed_guard();
DROP TRIGGER IF EXISTS trg_thematic_actions_closed_guard ON public.thematic_review_actions;
CREATE TRIGGER trg_thematic_actions_closed_guard BEFORE INSERT OR UPDATE OR DELETE ON public.thematic_review_actions
FOR EACH ROW EXECUTE FUNCTION public.thematic_review_closed_guard();
DROP TRIGGER IF EXISTS trg_thematic_evidence_closed_guard ON public.thematic_review_evidence;
CREATE TRIGGER trg_thematic_evidence_closed_guard BEFORE INSERT OR UPDATE OR DELETE ON public.thematic_review_evidence
FOR EACH ROW EXECUTE FUNCTION public.thematic_review_closed_guard();
