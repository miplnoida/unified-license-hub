-- Behaviour test for migration 0090 (rolled back). Permission routines are stubbed to "allowed" so the
-- test exercises the lifecycle logic; the scope rule itself is the platform's shared regulatory_scope_allows.
CREATE TEMP TABLE _calls (kind text, key text);
DROP FUNCTION IF EXISTS public.returns_notify(text, uuid, jsonb, text);
DROP FUNCTION IF EXISTS public.create_audit_log(text, uuid, text, jsonb);
CREATE FUNCTION public.returns_notify(_event_key text, _filing_id uuid, _payload jsonb DEFAULT '{}'::jsonb, _suffix text DEFAULT NULL)
RETURNS void LANGUAGE sql AS $$ INSERT INTO _calls VALUES ('notify:' || _event_key, _suffix) $$;
CREATE FUNCTION public.create_audit_log(_entity_type text, _entity_id uuid, _action text, _metadata jsonb DEFAULT NULL)
RETURNS void LANGUAGE sql AS $$ INSERT INTO _calls VALUES ('audit:' || _action, _metadata::text) $$;
CREATE OR REPLACE FUNCTION public.returns_require(_action text) RETURNS void LANGUAGE sql AS $$ SELECT $$;
CREATE OR REPLACE FUNCTION public.regulatory_scope_allows(_user_id uuid, _module text, _action text,
  _regulator_id uuid DEFAULT NULL, _sector_id uuid DEFAULT NULL, _sub_sector_id uuid DEFAULT NULL,
  _entity_id uuid DEFAULT NULL, _owner_id uuid DEFAULT NULL)
RETURNS boolean LANGUAGE sql AS $$ SELECT current_setting('test.in_scope', true) IS DISTINCT FROM 'no' $$;
CREATE OR REPLACE FUNCTION public.returns_can_prepare(_entity_id uuid) RETURNS boolean LANGUAGE sql AS $$ SELECT true $$;
SELECT set_config('request.jwt.claim.sub', gen_random_uuid()::text, true);

DO $$
DECLARE fil uuid := gen_random_uuid(); v1 uuid := gen_random_uuid(); v2 uuid := gen_random_uuid();
        ent uuid := gen_random_uuid(); q uuid := gen_random_uuid(); n int;
BEGIN
  INSERT INTO public.return_filings(id, filing_reference, entity_id, entity_reporting_obligation_id,
      reporting_period_id, return_definition_id, status, accepted_version_id)
  VALUES (fil, 'RF-T-2', ent, gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), 'SUBMITTED', v1);
  INSERT INTO public.return_filing_versions(id, return_filing_id, version_number, status, is_immutable, submitted_by)
  VALUES (v1, fil, 1, 'ACCEPTED', true, gen_random_uuid()),
         (v2, fil, 2, 'SUBMITTED', true, gen_random_uuid());

  -- Out of scope: refused.
  PERFORM set_config('test.in_scope', 'no', true);
  BEGIN
    PERFORM public.returns_review_filing(v2, 'ACCEPT', NULL);
    RAISE EXCEPTION 'out-of-scope acceptance was allowed';
  EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'scope refusal OK';
  END;
  PERFORM set_config('test.in_scope', 'yes', true);

  PERFORM public.returns_review_filing(v2, 'ACCEPT', NULL);
  SELECT count(*) INTO n FROM public.return_filing_versions WHERE return_filing_id = fil AND status = 'ACCEPTED';
  IF n <> 1 THEN RAISE EXCEPTION 'expected exactly one ACCEPTED version, found %', n; END IF;
  IF (SELECT status FROM public.return_filing_versions WHERE id = v1) <> 'SUPERSEDED' THEN
    RAISE EXCEPTION 'earlier accepted version was not superseded';
  END IF;
  IF (SELECT accepted_version_id FROM public.return_filings WHERE id = fil) <> v2 THEN
    RAISE EXCEPTION 'filing does not point at the new accepted version';
  END IF;

  -- Responding: only RFI / CORRECTION, only while OPEN.
  INSERT INTO public.return_filing_requests(id, return_filing_id, return_filing_version_id, request_kind, message, status)
  VALUES (q, fil, v2, 'COMMENT', 'Internal comment text', 'OPEN');
  BEGIN
    PERFORM public.returns_respond_to_request(q, 'Here is our response to you');
    RAISE EXCEPTION 'a COMMENT could be answered';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM NOT LIKE 'Only a request for information%' THEN RAISE; END IF;
    RAISE NOTICE 'kind refusal OK';
  END;
  UPDATE public.return_filing_requests SET request_kind = 'RFI', status = 'RESPONDED' WHERE id = q;
  BEGIN
    PERFORM public.returns_respond_to_request(q, 'Here is our response to you');
    RAISE EXCEPTION 'a closed request could be answered';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM NOT LIKE 'This request is no longer open%' THEN RAISE; END IF;
    RAISE NOTICE 'state refusal OK';
  END;
  UPDATE public.return_filing_requests SET status = 'OPEN' WHERE id = q;
  PERFORM public.returns_respond_to_request(q, 'Here is our response to you');
  IF (SELECT status FROM public.return_filing_requests WHERE id = q) <> 'RESPONDED' THEN
    RAISE EXCEPTION 'response not recorded';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM _calls WHERE kind = 'audit:RETURN_REQUEST_RESPONDED') THEN
    RAISE EXCEPTION 'response not audited';
  END IF;
  RAISE NOTICE 'ALL 0090 CHECKS PASSED';
END $$;
