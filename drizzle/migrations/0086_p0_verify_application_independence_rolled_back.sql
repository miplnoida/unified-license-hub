-- Verification only (P0, 2026-12-04). Every write below is rolled back by the sentinel
-- exception; the reference-number counter is put back when nobody else used it meanwhile.
DO $verify$
DECLARE
  v_uid uuid := 'd608b1e1-b530-4e12-ba8c-bd9bb97d90c9';  -- qa-e3-reg1@qa.olras.invalid (QA identity)
  v_existing_before text;
  v_existing_after text;
  v_seq_before bigint;
  v_seq_base bigint;
  v_seq_after bigint;
  v_max_issued bigint;
  v_a public.applications;
  v_a2 public.applications;
  v_b public.applications;
  v_c public.applications;
  v_d public.applications;
  v_row public.applications;
  v_sum_a text;
  v_refused boolean;
  v_links int;
  v_cu jsonb := jsonb_build_object('sector_id','17a9fbec-5377-4f3d-a7b8-e2c357966d23','sub_sector_id','fb630e15-a4a6-43d8-b002-ade1039f9edc','category_id','35a1df09-d480-4ff5-998a-1a0d91acbe21','sector_name','Credit Unions');
  v_msb jsonb := jsonb_build_object('sector_id','48c4caeb-3c31-408e-9cac-778e3e8fe7c6','sub_sector_id','90729f3e-475f-4909-86af-54baf4f7044d','category_id','b398dd1e-d169-4938-91d7-4ed470c4bda7','sector_name','Money Services Business');
BEGIN
  SELECT md5(string_agg(md5(x::text), ',' ORDER BY x.id)) INTO v_existing_before FROM public.applications x;
  SELECT last_value INTO v_seq_before FROM public.application_number_seq;
  SELECT max(substring(application_number from 'APP-\d{4}-(\d{6})$')::bigint) INTO v_max_issued FROM public.applications;
  -- A first, failed run of this check (refused at step 7) consumed 2024-2027; the counter stood at 2023 before it.
  v_seq_base := CASE WHEN v_seq_before = 2027 AND COALESCE(v_max_issued, 0) <= 2023 THEN 2023 ELSE v_seq_before END;

  BEGIN
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_uid, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_uid::text, true);
    IF auth.uid() IS DISTINCT FROM v_uid THEN RAISE EXCEPTION 'VERIFY: could not act as the QA applicant'; END IF;

    -- 1. A (Credit Unions), then the same request again
    v_a  := public.create_application_draft('Credit Unions', v_cu  || jsonb_build_object('client_request_id','verify-A'), NULL);
    v_a2 := public.create_application_draft('Credit Unions', v_cu  || jsonb_build_object('client_request_id','verify-A'), NULL);
    IF v_a2.id <> v_a.id THEN RAISE EXCEPTION 'VERIFY 1: a repeated request created a second application'; END IF;

    PERFORM public.application_draft_save(v_a.id, jsonb_build_object(
      'forms_data', jsonb_build_object('form-1', jsonb_build_object('x', 1)),
      'form_version_ids', jsonb_build_object('form-1', 'v1')));
    SELECT md5(x::text) INTO v_sum_a FROM public.applications x WHERE x.id = v_a.id;

    -- 2. B in another sector while A is open: separate ID and reference number, A untouched
    v_b := public.create_application_draft('Money Services Business', v_msb || jsonb_build_object('client_request_id','verify-B'), NULL);
    IF v_b.id = v_a.id THEN RAISE EXCEPTION 'VERIFY 2: the new application reused the open one'; END IF;
    IF v_b.application_number = v_a.application_number THEN RAISE EXCEPTION 'VERIFY 2: reference number reused'; END IF;
    IF v_b.data->>'sector_id' <> v_msb->>'sector_id' THEN RAISE EXCEPTION 'VERIFY 2: B has the wrong sector'; END IF;
    IF (SELECT md5(x::text) FROM public.applications x WHERE x.id = v_a.id) <> v_sum_a THEN
      RAISE EXCEPTION 'VERIFY 2: creating B changed A';
    END IF;

    -- 3. Saving B leaves A byte-identical
    PERFORM public.application_draft_save(v_b.id, jsonb_build_object(
      'forms_data', jsonb_build_object('form-2', jsonb_build_object('y', 2))));
    IF (SELECT md5(x::text) FROM public.applications x WHERE x.id = v_a.id) <> v_sum_a THEN
      RAISE EXCEPTION 'VERIFY 3: saving B changed A';
    END IF;

    -- 4. A save carrying another sector and another form: sector kept, earlier answers kept
    PERFORM public.application_draft_save(v_a.id, v_msb || jsonb_build_object(
      'forms_data', jsonb_build_object('form-3', jsonb_build_object('z', 3))), 'Money Services Business', NULL);
    SELECT * INTO v_row FROM public.applications WHERE id = v_a.id;
    IF v_row.data->>'sector_id' <> v_cu->>'sector_id' OR v_row.data->>'category_id' <> v_cu->>'category_id'
       OR v_row.data->>'sector_name' <> 'Credit Unions' THEN
      RAISE EXCEPTION 'VERIFY 4: a save changed the classification of A';
    END IF;
    IF NOT (v_row.data->'forms_data' ? 'form-1' AND v_row.data->'forms_data' ? 'form-3')
       OR v_row.data->'form_version_ids'->>'form-1' IS DISTINCT FROM 'v1'
       OR v_row.data->>'client_request_id' IS DISTINCT FROM 'verify-A' THEN
      RAISE EXCEPTION 'VERIFY 4: a save removed stored answers or details of A';
    END IF;
    SELECT * INTO v_row FROM public.applications WHERE id = v_b.id;
    IF v_row.data->'forms_data' ? 'form-1' OR v_row.data->'forms_data' ? 'form-3'
       OR NOT (v_row.data->'forms_data' ? 'form-2') THEN
      RAISE EXCEPTION 'VERIFY 4: answers crossed between A and B';
    END IF;

    -- 5. Requests without a shared token never merge (same sector, re-application allowed)
    v_c := public.create_application_draft('Money Services Business', v_msb, NULL);
    v_d := public.create_application_draft('Money Services Business', v_msb || jsonb_build_object('client_request_id','verify-D'), NULL);
    IF v_c.id IN (v_a.id, v_b.id) OR v_d.id IN (v_a.id, v_b.id, v_c.id) THEN
      RAISE EXCEPTION 'VERIFY 5: separate requests were merged';
    END IF;

    -- 6. Each application keeps its own link to the registration
    SELECT count(*) INTO v_links FROM public.registration_licensing_handoffs h
     WHERE h.application_id IN (v_a.id, v_b.id, v_c.id, v_d.id);
    IF v_links <> 4 THEN RAISE EXCEPTION 'VERIFY 6: expected 4 registration links, found %', v_links; END IF;

    -- 7. Submitted A is locked for its applicant, B stays editable.
    --    (The status is set the way the submission routine does it: inside the trusted context.)
    PERFORM set_config('app.workflow_mutation_context', 'trusted', true);
    UPDATE public.applications SET status = 'in_progress', submitted_at = now() WHERE id = v_a.id;
    PERFORM set_config('app.workflow_mutation_context', '', true);
    v_refused := false;
    BEGIN
      PERFORM public.application_draft_save(v_a.id, jsonb_build_object('forms_data', jsonb_build_object('form-1', jsonb_build_object('x', 99))));
    EXCEPTION WHEN insufficient_privilege THEN
      v_refused := true;
    END;
    IF NOT v_refused THEN RAISE EXCEPTION 'VERIFY 7: a submitted application accepted an edit'; END IF;
    PERFORM public.application_draft_save(v_b.id, jsonb_build_object('forms_data', jsonb_build_object('form-2', jsonb_build_object('y', 5))));
    IF (SELECT data->'forms_data'->'form-2'->>'y' FROM public.applications WHERE id = v_b.id) <> '5' THEN
      RAISE EXCEPTION 'VERIFY 7: B was not editable while A is under review';
    END IF;

    RAISE EXCEPTION 'verification complete - undo everything' USING ERRCODE = 'P0V01';
  EXCEPTION WHEN SQLSTATE 'P0V01' THEN
    NULL;  -- all writes of the block are undone
  END;

  SELECT md5(string_agg(md5(x::text), ',' ORDER BY x.id)) INTO v_existing_after FROM public.applications x;
  IF v_existing_after IS DISTINCT FROM v_existing_before THEN
    RAISE EXCEPTION 'VERIFY: existing applications changed';
  END IF;

  -- Give the reference numbers back when nobody else took one meanwhile.
  SELECT last_value INTO v_seq_after FROM public.application_number_seq;
  IF v_seq_after = v_seq_before + 4 THEN
    PERFORM setval('public.application_number_seq', v_seq_base, true);
  END IF;
END
$verify$;