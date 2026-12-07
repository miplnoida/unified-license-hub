DO $do$
DECLARE v_def text; v_new text;
BEGIN
  v_def := pg_get_functiondef('public.payment_finance_decide(uuid, text, text)'::regprocedure);
  v_new := regexp_replace(v_def, 'v_can boolean;\s*BEGIN',
    E'v_can boolean;\nBEGIN\n  SELECT NULL::uuid AS id, NULL::text AS status, NULL::uuid AS regulator_id, NULL::text AS application_number,\n         NULL::uuid AS applicant_id, NULL::text AS request_kind INTO v_app;');
  IF v_new = v_def THEN RAISE EXCEPTION 'payment_finance_decide: declaration block not found'; END IF;
  EXECUTE v_new;
END $do$;