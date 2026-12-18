-- Declaration/signing dates must be today or later at submission time.
-- Drafts and already-settled records are never rewritten. Guards run only on
-- submission/resubmission transitions and use the form version's own fields.

CREATE OR REPLACE FUNCTION public.declaration_date_field_matches(
  _type text,
  _label text,
  _field_name text,
  _section_title text
) RETURNS boolean
LANGUAGE sql IMMUTABLE
SET search_path TO 'public'
AS $$
  SELECT _type = 'date' AND (
    lower(btrim(regexp_replace(COALESCE(_label, ''), '[^a-zA-Z0-9]+', ' ', 'g'))) = ANY (ARRAY[
      'declaration date', 'date of declaration',
      'signature date', 'date of signature', 'date signed',
      'signing date', 'date of signing',
      'attestation date', 'date of attestation'
    ])
    OR COALESCE(_field_name, '') = ANY (ARRAY[
      'declaration_date', 'declarant_date', 'signature_date', 'signatory_date',
      'signing_date', 'date_signed', 'signed_date', 'attestation_date',
      'date_of_declaration', 'date_of_signature', 'date_of_signing', 'date_of_attestation'
    ])
    OR (
      COALESCE(_section_title, '') ~* '(^|[^a-z])(declaration|declarations|acknowledgement|acknowledgment|attestation|attestations)([^a-z]|$)'
      AND lower(btrim(regexp_replace(COALESCE(_label, ''), '[^a-zA-Z0-9]+', ' ', 'g'))) = 'date'
    )
  );
$$;

CREATE OR REPLACE FUNCTION public.declaration_date_answer_error(
  _version_id uuid,
  _answers jsonb,
  _today date DEFAULT current_date
) RETURNS text
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_field record;
  v_answer record;
BEGIN
  IF _version_id IS NULL OR _answers IS NULL OR jsonb_typeof(_answers) <> 'object' THEN
    RETURN NULL;
  END IF;

  FOR v_field IN
    SELECT f.field_name
      FROM public.form_fields f
     WHERE f.version_id = _version_id
       AND public.declaration_date_field_matches(f.field_type, f.label, f.field_name, f.section_title)
  LOOP
    FOR v_answer IN
      SELECT a.key, a.value
        FROM jsonb_each_text(_answers) a
       WHERE a.key = v_field.field_name
          OR (starts_with(a.key, v_field.field_name || '__')
              AND substring(a.key from length(v_field.field_name) + 3) ~ '^[0-9]+$')
    LOOP
      IF v_answer.value ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
         AND v_answer.value < COALESCE(_today, current_date)::text THEN
        RETURN 'Declaration date cannot be in the past.';
      END IF;
    END LOOP;
  END LOOP;
  RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION public.registration_declaration_date_error(
  _schema jsonb,
  _answers jsonb,
  _today date DEFAULT current_date
) RETURNS text
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_field record;
  v_answer record;
  v_name text;
BEGIN
  IF _schema IS NULL OR jsonb_typeof(_schema) <> 'array'
     OR _answers IS NULL OR jsonb_typeof(_answers) <> 'object' THEN
    RETURN NULL;
  END IF;

  FOR v_field IN
    SELECT c.value->'field' AS definition, s.value->>'title' AS section_title
      FROM jsonb_array_elements(_schema) s,
           jsonb_array_elements(COALESCE(s.value->'rows', '[]'::jsonb)) r,
           jsonb_array_elements(COALESCE(r.value->'columns', '[]'::jsonb)) c
     WHERE public.declaration_date_field_matches(
       c.value->'field'->>'type', c.value->'field'->>'label',
       c.value->'field'->>'fieldName', s.value->>'title')
  LOOP
    v_name := v_field.definition->>'fieldName';
    IF COALESCE(v_name, '') = '' THEN CONTINUE; END IF;
    FOR v_answer IN
      SELECT a.key, a.value
        FROM jsonb_each_text(_answers) a
       WHERE a.key = v_name
          OR (starts_with(a.key, v_name || '__')
              AND substring(a.key from length(v_name) + 3) ~ '^[0-9]+$')
    LOOP
      IF v_answer.value ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
         AND v_answer.value < COALESCE(_today, current_date)::text THEN
        RETURN 'Declaration date cannot be in the past.';
      END IF;
    END LOOP;
  END LOOP;
  RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION public.form_responses_declaration_date_guard()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE v_error text;
BEGIN
  IF lower(COALESCE(NEW.status, '')) = 'submitted'
     AND (TG_OP = 'INSERT' OR OLD.status IS DISTINCT FROM NEW.status
          OR OLD.response_data IS DISTINCT FROM NEW.response_data
          OR OLD.version_id IS DISTINCT FROM NEW.version_id) THEN
    v_error := public.declaration_date_answer_error(NEW.version_id, NEW.response_data);
    IF v_error IS NOT NULL THEN RAISE EXCEPTION '%', v_error; END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_form_responses_declaration_date_guard ON public.form_responses;
CREATE TRIGGER trg_form_responses_declaration_date_guard
  BEFORE INSERT OR UPDATE OF status, response_data, version_id ON public.form_responses
  FOR EACH ROW EXECUTE FUNCTION public.form_responses_declaration_date_guard();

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
  IF lower(COALESCE(NEW.status, '')) <> 'submitted'
     OR OLD.status IS NOT DISTINCT FROM NEW.status THEN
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
  BEFORE UPDATE OF status, data ON public.applications
  FOR EACH ROW EXECUTE FUNCTION public.applications_declaration_date_guard();

CREATE OR REPLACE FUNCTION public.return_filing_versions_declaration_date_guard()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_response record;
  v_error text;
BEGIN
  IF upper(COALESCE(NEW.status, '')) = 'SUBMITTED'
     AND OLD.status IS DISTINCT FROM NEW.status THEN
    FOR v_response IN
      SELECT fr.version_id, fr.response_data
        FROM public.return_filing_form_requirements r
        JOIN public.form_responses fr ON fr.id = r.form_response_id
       WHERE r.return_filing_version_id = NEW.id
    LOOP
      v_error := public.declaration_date_answer_error(v_response.version_id, v_response.response_data);
      IF v_error IS NOT NULL THEN RAISE EXCEPTION '%', v_error; END IF;
    END LOOP;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_return_filing_versions_declaration_date_guard ON public.return_filing_versions;
CREATE TRIGGER trg_return_filing_versions_declaration_date_guard
  BEFORE UPDATE OF status ON public.return_filing_versions
  FOR EACH ROW EXECUTE FUNCTION public.return_filing_versions_declaration_date_guard();

CREATE OR REPLACE FUNCTION public.fp_assessments_declaration_date_guard()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_version_id uuid;
  v_answers jsonb;
  v_error text;
BEGIN
  IF lower(COALESCE(NEW.status, '')) = 'submitted'
     AND OLD.status IS DISTINCT FROM NEW.status
     AND NEW.form_response_id IS NOT NULL THEN
    SELECT fr.version_id,
           CASE WHEN fr.response_data IS NULL OR fr.response_data = '{}'::jsonb
                THEN NEW.declaration_data ELSE fr.response_data END
      INTO v_version_id, v_answers
      FROM public.form_responses fr WHERE fr.id = NEW.form_response_id;
    v_error := public.declaration_date_answer_error(v_version_id, v_answers);
    IF v_error IS NOT NULL THEN RAISE EXCEPTION '%', v_error; END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_fp_assessments_declaration_date_guard ON public.fp_assessments;
CREATE TRIGGER trg_fp_assessments_declaration_date_guard
  BEFORE UPDATE OF status, declaration_data, form_response_id ON public.fp_assessments
  FOR EACH ROW EXECUTE FUNCTION public.fp_assessments_declaration_date_guard();

CREATE OR REPLACE FUNCTION public.declaration_invitations_declaration_date_guard()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_version_id uuid;
  v_answers jsonb;
  v_error text;
BEGIN
  IF upper(COALESCE(NEW.status, '')) = 'SUBMITTED'
     AND OLD.status IS DISTINCT FROM NEW.status THEN
    SELECT f.version_id INTO v_version_id FROM public.get_fp_declaration_form_public() f;
    SELECT a.declaration_data INTO v_answers FROM public.fp_assessments a WHERE a.id = NEW.assessment_id;
    v_error := public.declaration_date_answer_error(v_version_id, v_answers);
    IF v_error IS NOT NULL THEN RAISE EXCEPTION '%', v_error; END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_declaration_invitations_declaration_date_guard ON public.declaration_invitations;
CREATE TRIGGER trg_declaration_invitations_declaration_date_guard
  BEFORE UPDATE OF status ON public.declaration_invitations
  FOR EACH ROW EXECUTE FUNCTION public.declaration_invitations_declaration_date_guard();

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
     OR (TG_OP = 'UPDATE' AND OLD.status IS NOT DISTINCT FROM NEW.status
         AND OLD.entity_specific_data IS NOT DISTINCT FROM NEW.entity_specific_data) THEN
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

DROP TRIGGER IF EXISTS trg_registrations_declaration_date_guard ON public.registrations;
CREATE TRIGGER trg_registrations_declaration_date_guard
  BEFORE INSERT OR UPDATE OF status, entity_specific_data, sector_id, sub_sector_id, category_id ON public.registrations
  FOR EACH ROW EXECUTE FUNCTION public.registrations_declaration_date_guard();

REVOKE ALL ON FUNCTION public.declaration_date_field_matches(text, text, text, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.declaration_date_answer_error(uuid, jsonb, date) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.registration_declaration_date_error(jsonb, jsonb, date) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.form_responses_declaration_date_guard() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.applications_declaration_date_guard() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.return_filing_versions_declaration_date_guard() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.fp_assessments_declaration_date_guard() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.declaration_invitations_declaration_date_guard() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.registrations_declaration_date_guard() FROM PUBLIC, anon, authenticated;
