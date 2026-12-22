-- A thematic review reaches Closed only through an approved closure request (published report, verified actions, second-officer approval).
CREATE OR REPLACE FUNCTION public.thematic_review_close_guard()
RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public' AS $$
BEGIN
  IF NEW.status = 'closed' AND OLD.status IS DISTINCT FROM 'closed' AND COALESCE(NEW.closure_state,'') <> 'approved' THEN
    RAISE EXCEPTION 'closure_approval_required: a thematic review is closed only when its closure request has been approved by a second officer'
      USING ERRCODE='22023';
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_thematic_review_close_guard ON public.thematic_reviews;
CREATE TRIGGER trg_thematic_review_close_guard BEFORE UPDATE OF status ON public.thematic_reviews
FOR EACH ROW EXECUTE FUNCTION public.thematic_review_close_guard();
