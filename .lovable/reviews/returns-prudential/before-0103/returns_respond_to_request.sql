CREATE OR REPLACE FUNCTION public.returns_respond_to_request(_request_id uuid, _response text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_entity uuid;
BEGIN
  IF COALESCE(length(trim(_response)),0) < 10 THEN
    RAISE EXCEPTION 'Please provide a response of at least 10 characters';
  END IF;
  SELECT f.entity_id INTO v_entity FROM public.return_filing_requests q
    JOIN public.return_filings f ON f.id = q.return_filing_id WHERE q.id = _request_id;
  IF v_entity IS NULL THEN RAISE EXCEPTION 'Request not found'; END IF;
  IF NOT public.returns_can_file(v_entity) THEN
    RAISE EXCEPTION 'You are not authorised to respond for this entity' USING ERRCODE='42501';
  END IF;
  UPDATE public.return_filing_requests
     SET response_text = _response, status = 'RESPONDED', responded_at = now(),
         responded_by = auth.uid(), updated_at = now()
   WHERE id = _request_id AND status = 'OPEN';
END $function$
;
