-- N3 (DEF-E4-51)
REVOKE EXECUTE ON FUNCTION public._prudential_canonical_detect_run(uuid, text, uuid) FROM PUBLIC, anon, authenticated;
GRANT  EXECUTE ON FUNCTION public._prudential_canonical_detect_run(uuid, text, uuid) TO service_role;

-- N6 (DEF-E4-54, database part)
REVOKE EXECUTE ON FUNCTION public.resubmit_return(uuid, uuid, text) FROM PUBLIC, anon, authenticated;
GRANT  EXECUTE ON FUNCTION public.resubmit_return(uuid, uuid, text) TO service_role;

-- N5 (DEF-E4-53)
CREATE OR REPLACE FUNCTION public.review_narrative_field_allowed(_tbl text, _col text)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path TO 'public' AS $$
  SELECT (_tbl, _col) IN (
    ('applications','assessment_notes'), ('applications','decision_rationale'), ('applications','review_notes'),
    ('complaints','findings'), ('complaints','investigation_notes'), ('complaints','resolution_notes'),
    ('registrations','review_notes'), ('returns_filed','explanations'), ('returns_filed','reviewer_notes'))
$$;
REVOKE EXECUTE ON FUNCTION public.review_narrative_field_allowed(text, text) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION public.review_narrative_field_allowed(text, text) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.trg_review_narrative_fields_allowlist() RETURNS trigger
LANGUAGE plpgsql SET search_path TO 'public' AS $$
BEGIN
  IF NOT COALESCE(public.review_narrative_field_allowed(NEW.table_name, NEW.column_name), false) THEN
    RAISE EXCEPTION 'REVIEW_FIELD_NOT_ALLOWED' USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END $$;
REVOKE EXECUTE ON FUNCTION public.trg_review_narrative_fields_allowlist() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_review_narrative_fields_allowlist ON public.review_narrative_fields;
CREATE TRIGGER trg_review_narrative_fields_allowlist BEFORE INSERT OR UPDATE ON public.review_narrative_fields
  FOR EACH ROW EXECUTE FUNCTION public.trg_review_narrative_fields_allowlist();

CREATE OR REPLACE FUNCTION public.accept_review_suggestion(_suggestion_id uuid)
 RETURNS review_suggestions
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  s public.review_suggestions%ROWTYPE;
  reg record;
  _tbl text; _col text; _current text; _new text; _slice text;
BEGIN
  SELECT * INTO s FROM public.review_suggestions WHERE id = _suggestion_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'REVIEW_NOT_FOUND'; END IF;
  IF s.status <> 'pending' THEN RAISE EXCEPTION 'REVIEW_ALREADY_DECIDED'; END IF;
  PERFORM public._assert_review_action(auth.uid(), s.entity_type, s.entity_id, s.workflow_step_id, NULL, 'accept');

  SELECT table_name, column_name INTO _tbl, _col
    FROM public.review_narrative_fields
   WHERE entity_type = s.entity_type AND field_key = s.field_key;
  IF _tbl IS NULL THEN RAISE EXCEPTION 'REVIEW_UNKNOWN_FIELD'; END IF;
  IF NOT COALESCE(public.review_narrative_field_allowed(_tbl, _col), false) THEN
    RAISE EXCEPTION 'REVIEW_UNKNOWN_FIELD';
  END IF;

  EXECUTE format('SELECT %I FROM public.%I WHERE id = $1 FOR UPDATE', _col, _tbl)
    USING s.entity_id INTO _current;
  _current := COALESCE(_current, '');

  IF s.type = 'insert' THEN
    IF s.selection_start IS NULL OR s.selection_start < 0 OR s.selection_start > length(_current) THEN
      RAISE EXCEPTION 'REVIEW_SUGGESTION_STALE';
    END IF;
    _new := substr(_current, 1, s.selection_start) || COALESCE(s.suggested_text, '') || substr(_current, s.selection_start + 1);
  ELSE
    IF s.selection_start IS NULL OR s.selection_end IS NULL
       OR s.selection_start < 0 OR s.selection_end > length(_current)
       OR s.selection_end < s.selection_start THEN
      RAISE EXCEPTION 'REVIEW_SUGGESTION_STALE';
    END IF;
    _slice := substr(_current, s.selection_start + 1, s.selection_end - s.selection_start);
    IF s.original_text IS NOT NULL AND _slice <> s.original_text THEN
      RAISE EXCEPTION 'REVIEW_SUGGESTION_STALE';
    END IF;
    IF s.type = 'delete' THEN
      _new := substr(_current, 1, s.selection_start) || substr(_current, s.selection_end + 1);
    ELSE -- replace
      _new := substr(_current, 1, s.selection_start) || COALESCE(s.suggested_text, '') || substr(_current, s.selection_end + 1);
    END IF;
  END IF;

  EXECUTE format('UPDATE public.%I SET %I = $1 WHERE id = $2', _tbl, _col) USING _new, s.entity_id;

  UPDATE public.review_suggestions
     SET status = 'accepted', decided_by = auth.uid(), decided_at = now()
   WHERE id = _suggestion_id RETURNING * INTO s;
  RETURN s;
END $function$;