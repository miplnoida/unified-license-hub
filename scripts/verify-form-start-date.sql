-- Verifies the form start-date rule and availability (migration 0092).
-- Everything runs inside one block that always ends with an exception, so
-- nothing is kept. Success is the message "VERIFIED_AND_ROLLED_BACK ...".
DO $verify$
DECLARE
  v_sector uuid := (SELECT id FROM public.sectors ORDER BY created_at LIMIT 1);
  v_today_form uuid := gen_random_uuid();
  v_future_form uuid := gen_random_uuid();
  v_v1 uuid := gen_random_uuid();
  v_v2 uuid := gen_random_uuid();
  v_future uuid := gen_random_uuid();
  v_schema jsonb := '[{"id":"section-1","title":"Details","fields":[{"id":"field-1","type":"text","fieldName":"applicant_name"}],"rows":[]}]'::jsonb;
  v_today_start timestamptz := (public.business_today()::timestamp AT TIME ZONE 'UTC') - public.business_utc_offset();
  v_before timestamptz;
  v_refused boolean;
  v_set jsonb;
  v_pick uuid;
BEGIN
  -- act as a signed-in administrator: the rule covers admin actions only
  PERFORM set_config('request.jwt.claims', json_build_object('sub', gen_random_uuid(), 'role', 'authenticated')::text, true);
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'could not act as a signed-in user'; END IF;

  INSERT INTO public.form_templates (id, name, status, form_type, sector_id)
  VALUES (v_today_form, 'Start date check - available today', 'published', 'pre_license', v_sector),
         (v_future_form, 'Start date check - starts tomorrow', 'published', 'pre_license', v_sector);

  -- 1. publishing with yesterday is refused with the field message
  v_refused := false;
  BEGIN
    INSERT INTO public.form_versions (id, template_id, version, schema_snapshot, status, effective_from)
    VALUES (gen_random_uuid(), v_today_form, 1, v_schema, 'published', v_today_start - interval '1 day');
  EXCEPTION WHEN OTHERS THEN
    v_refused := SQLERRM = 'Start date must be today or later.';
  END;
  IF NOT v_refused THEN RAISE EXCEPTION '1: publishing with yesterday was not refused with the required message'; END IF;

  -- 2. saving a draft with yesterday is refused the same way
  v_refused := false;
  BEGIN
    INSERT INTO public.form_versions (id, template_id, version, schema_snapshot, status, effective_from)
    VALUES (gen_random_uuid(), v_today_form, 1, v_schema, 'draft', v_today_start - interval '1 day');
  EXCEPTION WHEN OTHERS THEN
    v_refused := SQLERRM = 'Start date must be today or later.';
  END;
  IF NOT v_refused THEN RAISE EXCEPTION '2: saving a draft with yesterday was not refused'; END IF;

  -- 3. today is accepted and the form is available at once
  INSERT INTO public.form_versions (id, template_id, version, schema_snapshot, status, effective_from)
  VALUES (v_v1, v_today_form, 1, v_schema, 'published', v_today_start);
  IF public.form_template_awaiting_start(v_today_form) THEN RAISE EXCEPTION '3: a form published for today is not available'; END IF;

  -- 4. a future date is accepted and the form is held back until then
  INSERT INTO public.form_versions (id, template_id, version, schema_snapshot, status, effective_from)
  VALUES (v_future, v_future_form, 1, v_schema, 'published', v_today_start + interval '1 day');
  IF NOT public.form_template_awaiting_start(v_future_form) THEN RAISE EXCEPTION '4: a future-dated form is available early'; END IF;

  v_set := public.application_resolve_form_set(NULL, v_sector, NULL, NULL, NULL, 'pre_license');
  IF v_set->>'source' = 'template_taxonomy' THEN
    IF NOT EXISTS (SELECT 1 FROM jsonb_array_elements(v_set->'items') i WHERE i->>'template_id' = v_today_form::text AND i->>'form_version_id' = v_v1::text) THEN
      RAISE EXCEPTION '4: the form published for today is missing from the forms offered';
    END IF;
    IF EXISTS (SELECT 1 FROM jsonb_array_elements(v_set->'items') i WHERE i->>'template_id' = v_future_form::text) THEN
      RAISE EXCEPTION '4: the future-dated form is offered before its start date';
    END IF;
  END IF;

  -- 5. changing a started version's date to the past is refused and the saved date is kept
  SELECT effective_from INTO v_before FROM public.form_versions WHERE id = v_v1;
  v_refused := false;
  BEGIN
    UPDATE public.form_versions SET effective_from = v_today_start - interval '3 days' WHERE id = v_v1;
  EXCEPTION WHEN OTHERS THEN
    v_refused := SQLERRM = 'Start date must be today or later.';
  END;
  IF NOT v_refused OR (SELECT effective_from FROM public.form_versions WHERE id = v_v1) IS DISTINCT FROM v_before THEN
    RAISE EXCEPTION '5: moving a start date into the past was not refused, or the saved date changed';
  END IF;
  -- other edits to an already started version are still allowed
  UPDATE public.form_versions SET change_notes = 'still editable after its start date' WHERE id = v_v1;

  -- 6. V2 scheduled for a future date: V1 is still the version for new applications
  INSERT INTO public.form_versions (id, template_id, version, schema_snapshot, status, effective_from)
  VALUES (v_v2, v_today_form, 2, v_schema, 'published', v_today_start + interval '5 days');
  SELECT fv.id INTO v_pick FROM public.form_versions fv
   WHERE fv.template_id = v_today_form AND fv.status = 'published'
     AND (fv.effective_from IS NULL OR fv.effective_from <= now())
     AND (fv.effective_until IS NULL OR fv.effective_until >= now())
   ORDER BY fv.version DESC LIMIT 1;
  IF v_pick IS DISTINCT FROM v_v1 THEN RAISE EXCEPTION '6: V2 is served before its start date'; END IF;

  -- 7. once the start date has arrived the form is available without republishing
  --    (the clock cannot be moved, so the stored date is moved by a system step)
  PERFORM set_config('request.jwt.claims', '', true);
  UPDATE public.form_versions SET effective_from = now() - interval '1 second' WHERE id IN (v_future, v_v2);
  IF public.form_template_awaiting_start(v_future_form) THEN RAISE EXCEPTION '7: the form did not become available on its start date'; END IF;
  SELECT fv.id INTO v_pick FROM public.form_versions fv
   WHERE fv.template_id = v_today_form AND fv.status = 'published'
     AND (fv.effective_from IS NULL OR fv.effective_from <= now())
     AND (fv.effective_until IS NULL OR fv.effective_until >= now())
   ORDER BY fv.version DESC LIMIT 1;
  IF v_pick IS DISTINCT FROM v_v2 THEN RAISE EXCEPTION '7: V2 is not used from its start date'; END IF;

  RAISE EXCEPTION 'VERIFIED_AND_ROLLED_BACK: start-date rule and availability checks 1-7 passed (set source: %)', v_set->>'source';
END
$verify$;
