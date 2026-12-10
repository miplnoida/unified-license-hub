-- Verifies that an application keeps the form version it started with
-- (migration 0093). Everything runs inside one block that always ends with an
-- exception, so nothing is kept. Success is "VERIFIED_AND_ROLLED_BACK ...".
DO $verify$
DECLARE
  v_users uuid[] := ARRAY(SELECT p.id FROM public.profiles p
                           WHERE p.email LIKE '%@qa.olras.invalid'
                             AND NOT EXISTS (SELECT 1 FROM public.applications a WHERE a.applicant_id = p.id)
                           ORDER BY p.email LIMIT 3);
  v_form uuid := gen_random_uuid();
  v_form2 uuid := gen_random_uuid();
  v_v2 uuid := gen_random_uuid();
  v_v3 uuid := gen_random_uuid();
  v_v3_draft uuid := gen_random_uuid();
  v_f2_v2 uuid := gen_random_uuid();
  v_f2_v3 uuid := gen_random_uuid();
  v_app_a uuid := gen_random_uuid();
  v_app_b uuid := gen_random_uuid();
  v_app_c uuid := gen_random_uuid();
  v_schema2 jsonb := '[{"id":"s1","title":"Details","fields":[{"id":"f1","type":"text","fieldName":"applicant_name"}],"rows":[]}]'::jsonb;
  v_schema3 jsonb := '[{"id":"s1","title":"Details","fields":[{"id":"g1","type":"text","fieldName":"applicant_name"},{"id":"g2","type":"text","fieldName":"new_one","required":true},{"id":"g3","type":"text","fieldName":"new_two"},{"id":"g4","type":"text","fieldName":"new_three"}],"rows":[]}]'::jsonb;
  v_res jsonb;
  v_pin uuid;
BEGIN
  IF coalesce(array_length(v_users, 1), 0) < 3 THEN RAISE EXCEPTION 'need three QA accounts without applications'; END IF;

  INSERT INTO public.form_templates (id, name, status, form_type)
  VALUES (v_form, 'Version pinning check', 'published', 'pre_license'),
         (v_form2, 'Version pinning check - future start', 'published', 'pre_license');

  -- system writes (no signed-in user) so past start dates can be set up
  INSERT INTO public.form_versions (id, template_id, version, schema_snapshot, status, semantic_version, effective_from, published_at)
  VALUES (v_v2, v_form, 2, v_schema2, 'published', '2.0', now() - interval '30 days', now() - interval '30 days'),
         (v_v3_draft, v_form, 3, v_schema3, 'draft', '3.0', NULL, NULL),
         (v_f2_v2, v_form2, 2, v_schema2, 'published', '2.0', now() - interval '30 days', now() - interval '30 days'),
         (v_f2_v3, v_form2, 3, v_schema3, 'published', '3.0', now() + interval '5 days', now());

  INSERT INTO public.applications (id, applicant_id, license_type, status, request_kind, data)
  VALUES (v_app_a, v_users[1], 'Version pinning check', 'draft', 'INITIAL', '{}'::jsonb),
         (v_app_b, v_users[2], 'Version pinning check', 'draft', 'INITIAL', '{}'::jsonb),
         (v_app_c, v_users[3], 'Version pinning check', 'draft', 'INITIAL', '{}'::jsonb);

  -- 1. while V3.0 is a draft, a new application receives V2.0
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_users[1], 'role', 'authenticated')::text, true);
  v_res := public.resolve_application_form_version(v_app_a, v_form);
  IF v_res->>'version_id' IS DISTINCT FROM v_v2::text THEN RAISE EXCEPTION '1: new application did not receive V2.0 while V3.0 is a draft: %', v_res; END IF;

  -- 2. a version still waiting for its start date is not given out
  v_res := public.resolve_application_form_version(v_app_a, v_form2);
  IF v_res->>'version_id' IS DISTINCT FROM v_f2_v2::text THEN RAISE EXCEPTION '2: future-dated V3.0 was given out early: %', v_res; END IF;

  -- application C has its requirement pinned to V2.0 before any form was opened
  PERFORM set_config('request.jwt.claims', NULL, true);
  INSERT INTO public.application_form_requirements (application_id, template_id, form_version_id, is_required, sequence)
  VALUES (v_app_c, v_form, v_v2, true, 0);

  -- V3.0 is published and V2.0's availability period has ended
  DELETE FROM public.form_versions WHERE id = v_v3_draft;
  INSERT INTO public.form_versions (id, template_id, version, schema_snapshot, status, semantic_version, effective_from, published_at)
  VALUES (v_v3, v_form, 4, v_schema3, 'published', '3.0', now() - interval '1 hour', now());
  UPDATE public.form_versions SET effective_until = now() - interval '2 days' WHERE id = v_v2;

  -- 3. the application started on V2.0 stays on V2.0 (and can still be edited)
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_users[1], 'role', 'authenticated')::text, true);
  IF NOT public.application_applicant_can_edit(v_app_a) THEN RAISE EXCEPTION '3: set-up application is not editable'; END IF;
  v_res := public.resolve_application_form_version(v_app_a, v_form);
  IF v_res->>'version_id' IS DISTINCT FROM v_v2::text THEN RAISE EXCEPTION '3: started application was moved off V2.0: %', v_res; END IF;
  IF (SELECT count(*) FROM public.application_form_versions WHERE application_id = v_app_a AND template_id = v_form AND status = 'active' AND version_id = v_v2) <> 1 THEN
    RAISE EXCEPTION '3: stored version of the started application changed';
  END IF;

  -- 4. a separate new application receives V3.0
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_users[2], 'role', 'authenticated')::text, true);
  v_res := public.resolve_application_form_version(v_app_b, v_form);
  IF v_res->>'version_id' IS DISTINCT FROM v_v3::text THEN RAISE EXCEPTION '4: new application did not receive V3.0: %', v_res; END IF;

  -- 5. an application whose requirement was pinned to V2.0 opens V2.0, not the newest
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_users[3], 'role', 'authenticated')::text, true);
  v_res := public.resolve_application_form_version(v_app_c, v_form);
  IF v_res->>'version_id' IS DISTINCT FROM v_v2::text THEN RAISE EXCEPTION '5: pinned requirement was ignored: %', v_res; END IF;

  -- 6. at submission the requirement is checked against the version the application holds
  PERFORM set_config('request.jwt.claims', NULL, true);
  INSERT INTO public.application_form_requirements (application_id, template_id, form_version_id, is_required, sequence)
  VALUES (v_app_a, v_form, v_v3, true, 0)
  RETURNING form_version_id INTO v_pin;
  IF v_pin IS DISTINCT FROM v_v2 THEN RAISE EXCEPTION '6: requirement was pinned to the newest version instead of the started one'; END IF;

  -- 7. a new application's requirement still takes the newest version
  DELETE FROM public.application_form_versions WHERE application_id = v_app_b;
  INSERT INTO public.application_form_requirements (application_id, template_id, form_version_id, is_required, sequence)
  VALUES (v_app_b, v_form, v_v3, true, 0)
  RETURNING form_version_id INTO v_pin;
  IF v_pin IS DISTINCT FROM v_v3 THEN RAISE EXCEPTION '7: new application requirement lost the newest version'; END IF;

  RAISE EXCEPTION 'VERIFIED_AND_ROLLED_BACK checks 1-7 passed';
END
$verify$;
