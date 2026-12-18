CREATE OR REPLACE FUNCTION public.form_responses_declaration_date_guard()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE v_error text;
BEGIN
  IF lower(COALESCE(NEW.status, '')) = 'submitted'
     AND (TG_OP = 'INSERT' OR OLD.status IS DISTINCT FROM NEW.status) THEN
    v_error := public.declaration_date_answer_error(NEW.version_id, NEW.response_data);
    IF v_error IS NOT NULL THEN RAISE EXCEPTION '%', v_error; END IF;
  END IF;
  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.registrations_declaration_date_guard()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_schema jsonb;
  v_error text;
BEGIN
  IF lower(COALESCE(NEW.status, '')) <> 'pending_review'
     OR (TG_OP = 'UPDATE' AND OLD.status IS NOT DISTINCT FROM NEW.status) THEN
    RETURN NEW;
  END IF;

  SELECT c.form_schema INTO v_schema
    FROM public.registration_form_configs c
   WHERE c.is_active = true
     AND (c.category_id IS NULL OR c.category_id = NEW.category_id)
     AND (c.sub_sector_id IS NULL OR c.sub_sector_id = NEW.sub_sector_id)
     AND (c.sector_id IS NULL OR c.sector_id = NEW.sector_id)
   ORDER BY (CASE WHEN c.category_id IS NOT NULL THEN 3
                  WHEN c.sub_sector_id IS NOT NULL THEN 2
                  WHEN c.sector_id IS NOT NULL THEN 1
                  WHEN c.is_default THEN 0 ELSE -0.5 END) DESC
   LIMIT 1;

  v_error := public.registration_declaration_date_error(v_schema, NEW.entity_specific_data);
  IF v_error IS NOT NULL THEN RAISE EXCEPTION '%', v_error; END IF;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.form_responses_declaration_date_guard() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.registrations_declaration_date_guard() FROM PUBLIC, anon, authenticated;
