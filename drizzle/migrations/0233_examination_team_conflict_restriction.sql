CREATE OR REPLACE FUNCTION public.examination_team_conflict_guard()
 RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $f$
BEGIN
  IF auth.uid() IS NULL OR NOT public.examination_is_prudential(NEW.examination_id) THEN RETURN NEW; END IF;
  IF COALESCE(NEW.conflict_declared, false) THEN
    IF length(btrim(COALESCE(NEW.conflict_notes,''))) < 10 THEN
      RAISE EXCEPTION 'conflict_details_required: describe the declared conflict of interest in at least 10 characters' USING ERRCODE='22023'; END IF;
    IF NEW.team_role IN ('lead_examiner','reviewer') THEN
      RAISE EXCEPTION 'conflict_restricts_role: a member with a declared conflict of interest cannot lead or review this examination' USING ERRCODE='22023'; END IF;
  END IF;
  RETURN NEW;
END $f$;
DROP TRIGGER IF EXISTS trg_exam_team_conflict_guard ON public.examination_team_members;
CREATE TRIGGER trg_exam_team_conflict_guard BEFORE INSERT OR UPDATE ON public.examination_team_members
  FOR EACH ROW EXECUTE FUNCTION public.examination_team_conflict_guard();