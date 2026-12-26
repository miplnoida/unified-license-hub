-- A prudential assessment period ends on or after the day it starts, whichever command writes it.
CREATE OR REPLACE FUNCTION public.tg_prudential_assessment_period() RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public' AS $$
BEGIN
  IF NEW.period_start IS NOT NULL AND NEW.period_end IS NOT NULL AND NEW.period_end < NEW.period_start THEN
    RAISE EXCEPTION 'The period end must be on or after the period start.' USING ERRCODE='22023';
  END IF;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.tg_prudential_assessment_period() FROM PUBLIC, anon, authenticated;
CREATE TRIGGER trg_prudential_assessment_period BEFORE INSERT OR UPDATE OF period_start, period_end ON public.prudential_assessments
  FOR EACH ROW EXECUTE FUNCTION public.tg_prudential_assessment_period();
