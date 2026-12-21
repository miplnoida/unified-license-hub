CREATE OR REPLACE FUNCTION public.fp_assessment_initiate_for_application(
  _individual_id uuid,
  _application_ref text,
  _declaration_data jsonb DEFAULT '{}'::jsonb,
  _role_id uuid DEFAULT NULL,
  _licensee_id uuid DEFAULT NULL,
  _role_note text DEFAULT NULL
) RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid := auth.uid();
  _ref text := btrim(COALESCE(_application_ref, ''));
  _app record;
  _created jsonb;
  _assessment_id uuid;
  _link_id uuid;
BEGIN
  PERFORM public.enforce_permission('fit_and_proper_initiation','initiate_assessment');

  IF _ref = '' THEN
    RAISE EXCEPTION 'application reference is required' USING ERRCODE = '22023';
  END IF;

  SELECT a.id, a.application_number, a.regulator_id, a.status
    INTO _app
    FROM public.applications a
   WHERE a.application_number = _ref
      OR (_ref ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' AND a.id = _ref::uuid)
   LIMIT 1;

  -- One answer for "does not exist" and "not yours to see".
  IF _app.id IS NULL OR NOT public.can_read_application(_uid, _app.id) THEN
    RAISE EXCEPTION 'application % was not found', _ref USING ERRCODE = '22023';
  END IF;
  IF _app.status IN ('approved','rejected','draft','cancelled','withdrawn') THEN
    RAISE EXCEPTION 'application % is % and cannot take a new fit and proper case', _app.application_number, _app.status
      USING ERRCODE = '22023';
  END IF;

  _created := public.fp_assessment_initiate(
    _individual_id,
    'initial',
    COALESCE(_declaration_data, '{}'::jsonb)
      || jsonb_build_object('linked_application_id', _app.application_number),
    _role_id,
    _licensee_id,
    _app.regulator_id);
  _assessment_id := (_created->>'id')::uuid;

  INSERT INTO public.application_fp_links (application_id, assessment_id, role_note, is_required, linked_by)
  VALUES (_app.id, _assessment_id, NULLIF(btrim(COALESCE(_role_note, '')), ''), true, _uid)
  RETURNING id INTO _link_id;

  PERFORM public.fp_audit_event(
    'fp.assessment.application_linked', 'fp_assessment', _assessment_id, NULL,
    jsonb_build_object('application_id', _app.id, 'application_number', _app.application_number, 'link_id', _link_id),
    jsonb_build_object('individual_id', _individual_id, 'assessment_id', _assessment_id, 'application_id', _app.id),
    NULL, 'CREATE');

  RETURN _created || jsonb_build_object('application_id', _app.id, 'application_link_id', _link_id);
END;
$function$;

REVOKE ALL ON FUNCTION public.fp_assessment_initiate_for_application(uuid, text, jsonb, uuid, uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fp_assessment_initiate_for_application(uuid, text, jsonb, uuid, uuid, text) TO authenticated, service_role;