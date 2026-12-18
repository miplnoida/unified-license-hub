CREATE OR REPLACE FUNCTION public.applications_declaration_date_guard()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_entry record;
  v_version_text text;
  v_error text;
BEGIN
  IF NOT (
    (lower(COALESCE(NEW.status, '')) = 'submitted' AND OLD.status IS DISTINCT FROM NEW.status)
    OR (NEW.submitted_at IS NOT NULL AND OLD.submitted_at IS NULL)
  ) THEN
    RETURN NEW;
  END IF;
  IF jsonb_typeof(NEW.data->'forms_data') <> 'object' THEN RETURN NEW; END IF;

  FOR v_entry IN SELECT a.key, a.value FROM jsonb_each(NEW.data->'forms_data') a LOOP
    v_version_text := NEW.data->'form_version_ids'->>v_entry.key;
    IF COALESCE(v_version_text, '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
      CONTINUE;
    END IF;
    v_error := public.declaration_date_answer_error(v_version_text::uuid, v_entry.value);
    IF v_error IS NOT NULL THEN RAISE EXCEPTION '%', v_error; END IF;
  END LOOP;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_applications_declaration_date_guard ON public.applications;
CREATE TRIGGER trg_applications_declaration_date_guard
  BEFORE UPDATE OF status, data, submitted_at ON public.applications
  FOR EACH ROW EXECUTE FUNCTION public.applications_declaration_date_guard();

REVOKE ALL ON FUNCTION public.applications_declaration_date_guard() FROM PUBLIC, anon, authenticated;
