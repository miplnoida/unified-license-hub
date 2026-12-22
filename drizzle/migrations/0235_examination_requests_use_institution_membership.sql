CREATE OR REPLACE FUNCTION public.examination_institution_user(_user uuid, _entity_id uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT _user IS NOT NULL AND _entity_id IS NOT NULL AND public.has_external_role(_user)
     AND EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _user AND p.status = 'active')
     AND (EXISTS (SELECT 1 FROM public.entity_user_access eua
                   WHERE eua.entity_id = _entity_id AND eua.user_id = _user
                     AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date))
          OR EXISTS (SELECT 1 FROM public.entity_user_memberships m
                      WHERE m.entity_id = _entity_id AND m.user_id = _user
                        AND public.entity_membership_current(m.status, m.effective_from, m.effective_to))
          OR EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _user AND p.licensee_id = _entity_id));
$f$;
REVOKE ALL ON FUNCTION public.examination_institution_user(uuid, uuid) FROM PUBLIC, anon;
COMMENT ON FUNCTION public.examination_institution_user(uuid, uuid) IS 'Institution user of this institution: the same membership sources that decide who answers supervisory actions.';

CREATE OR REPLACE FUNCTION public.examination_data_request_respond(_request_id uuid, _response text, _document_ids uuid[] DEFAULT '{}'::uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid(); _r public.examination_data_requests; _e public.examinations; _docs uuid[];
BEGIN
  IF _uid IS NULL THEN RAISE EXCEPTION 'not_authorized: authentication required' USING ERRCODE='42501'; END IF;
  SELECT * INTO _r FROM public.examination_data_requests WHERE id = _request_id FOR UPDATE;
  IF _r.id IS NOT NULL THEN SELECT * INTO _e FROM public.examinations WHERE id = _r.examination_id; END IF;
  IF _r.id IS NULL OR _r.status = 'draft' OR NOT public.examination_institution_user(_uid, _e.entity_id) THEN
    RAISE EXCEPTION 'not_authorized: this information request is not addressed to your institution' USING ERRCODE='42501'; END IF;
  IF _r.status NOT IN ('issued','partially_received') THEN
    RAISE EXCEPTION 'request_not_open: this information request has already been answered or closed' USING ERRCODE='22023'; END IF;
  IF _e.stage IN ('closed','cancelled') THEN
    RAISE EXCEPTION 'request_not_open: the examination is closed' USING ERRCODE='22023'; END IF;
  IF length(btrim(COALESCE(_response,''))) < 10 THEN
    RAISE EXCEPTION 'response_required: write a response of at least 10 characters' USING ERRCODE='22023'; END IF;
  SELECT COALESCE(array_agg(DISTINCT d), '{}'::uuid[]) INTO _docs FROM unnest(_r.response_document_ids || COALESCE(_document_ids,'{}'::uuid[])) d WHERE d IS NOT NULL;
  UPDATE public.examination_data_requests
     SET status = 'responded', entity_response = btrim(_response), responded_at = now(), responded_by = _uid,
         response_document_ids = _docs, updated_at = now()
   WHERE id = _request_id;
  INSERT INTO public.examination_events(examination_id, event_type, actor_id, notes, metadata)
  VALUES (_r.examination_id, 'data_request_institution_response', _uid, _r.title,
          jsonb_build_object('request_id', _request_id, 'reference', _r.reference, 'documents', COALESCE(cardinality(_docs),0)));
  IF _r.requested_by IS NOT NULL THEN
    PERFORM public.create_notification(_r.requested_by, 'Information request answered',
      'The institution answered ' || COALESCE(_r.reference,'an information request') || ' (' || _r.title || ').', 'info', 'examination', _r.examination_id::text);
  END IF;
  RETURN jsonb_build_object('ok', true, 'status', 'responded', 'documents', COALESCE(cardinality(_docs),0));
END $function$;

CREATE OR REPLACE FUNCTION public.entity_examination_requests()
 RETURNS TABLE(id uuid, reference text, title text, description text, data_format text, due_date date, priority text, status text, issued_at timestamp with time zone, entity_response text, outstanding_items text, responded_at timestamp with time zone, received_at timestamp with time zone, response_document_ids uuid[], examination_reference text, entity_id uuid, entity_name text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT r.id, r.reference, r.title, r.description, r.data_format, r.due_date, r.priority, r.status, r.issued_at, r.entity_response,
         r.outstanding_items, r.responded_at, r.received_at, r.response_document_ids, e.reference, e.entity_id, l.name
    FROM public.examination_data_requests r
    JOIN public.examinations e ON e.id = r.examination_id
    JOIN public.licensees l ON l.id = e.entity_id
   WHERE r.status <> 'draft' AND auth.uid() IS NOT NULL
     AND public.examination_institution_user(auth.uid(), e.entity_id)
   ORDER BY r.issued_at DESC NULLS LAST, r.id;
$function$;

CREATE OR REPLACE FUNCTION public.examination_notify_institution(_entity_id uuid, _title text, _message text, _examination_id uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _u record; _n integer := 0;
BEGIN
  FOR _u IN SELECT p.id FROM public.profiles p
             WHERE p.status = 'active' AND public.examination_institution_user(p.id, _entity_id) LOOP
    PERFORM public.create_notification(_u.id, _title, _message, 'info', 'examination_request', _examination_id::text);
    _n := _n + 1;
  END LOOP;
  RETURN _n;
END $function$;
