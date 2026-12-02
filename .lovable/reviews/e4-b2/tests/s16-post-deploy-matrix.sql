DO $harness$
DECLARE res text := '';
 s uuid := '63f05552-b081-41a8-bac5-0dc3666e4fc9';   -- qa-s12-probe-1 (applicant, no institution)
 e uuid := 'c25f633d-2b01-4e80-9b7d-0aa5a48c6402';   -- QA-E3 Registration Applicant Ltd
BEGIN
  SET LOCAL lock_timeout = '3s';

  CREATE TEMP TABLE s16_errs (i int, m text);
  CREATE FUNCTION pg_temp.s16_eval(s uuid, e uuid) RETURNS text LANGUAGE plpgsql AS $ev$
  DECLARE q text; o text := ''; r text;
    l uuid := 'b69c4767-20c8-4d19-b314-e4e324ab3c81'; a uuid := 'f964efe5-6049-4dc7-bfdf-a7cd9b15771a';
    pa uuid := 'c9130446-49c4-48a9-8989-2c17abb96c91';
    qs text[] := ARRAY[
     'public.can_read_fp_licensee($1,$2)', 'public.can_read_license($1,$3)', 'public.can_read_prudential_entity($1,$2)',
     'public.can_read_return_filed_row($1,$2,NULL,NULL,NULL)', 'public.compliance_return_can_file($1,$3,NULL)',
     'public.compliance_return_can_file($1,$3,$2)', 'public.entity_access_is_member($1,$2,false)',
     'public.entity_external_read_access($1,$2)', 'public.entity_membership_capability($1,$2,''view_status'')',
     'EXISTS (SELECT 1 FROM public.external_user_entity_ids($1) x WHERE x = $2)', 'public.is_primary_user_of($2,$1)',
     'public.is_prudential_action_entity_user($1,$5)', 'EXISTS (SELECT 1 FROM public.prudential_visible_entities($1) x WHERE x.id = $2)',
     'jsonb_array_length(public.sec_user_memberships($1)) > 0', 'EXISTS (SELECT 1 FROM public.entity_license_entitlements($2))',
     'public.entity_self_profile($2) IS NOT NULL', 'public.entity_structure_can_view($2)', 'public.entity_structure_overview($2) IS NOT NULL',
     'public.wb_entity_member($2)', 'public.wb_membership_capability($2,''view_status'')', 'public.post_license_fp_overview($4) IS NOT NULL',
     '(public.withdraw_application($4,''QA S16 behaviour check, cancelled''))->>''code'' IS DISTINCT FROM ''FORBIDDEN''',
     'public.set_application_establishment_target($4,NULL) IS NOT NULL', 'public.application_draft_save($4,''{}''::jsonb) IS NOT NULL',
     '(public.create_application_draft(''QA S16'',''{}''::jsonb)).entity_id = $2',
     'public.can_access_review_entity($1,''return'',(SELECT id FROM public.returns_filed WHERE entity_id = $2 LIMIT 1))',
     'public.finalize_complaint_with_attachments((SELECT id FROM public.complaints WHERE licensee_id = $2 LIMIT 1),''{}''::uuid[]) IS NOT NULL',
     'EXISTS (SELECT 1 FROM public.licenses l JOIN public.licensees lic ON lic.license_id = l.id JOIN public.entity_user_access eua ON eua.entity_id = lic.id WHERE l.id = $3 AND eua.user_id = $1 AND eua.is_active = true)',
     'EXISTS (SELECT 1 FROM public.licenses l JOIN public.licensees lic ON lic.license_id = l.id JOIN public.entity_user_access eua ON eua.entity_id = lic.id WHERE l.id = $3 AND eua.user_id = $1 AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date))'];
    ps text[] := ARRAY['prudential_action_responses','prudential_action_events','legacy_supervisory_plans','legacy_supervisory_plan_actions',
     'post_license_acknowledgements','post_license_effects','regulated_establishments','regulated_establishment_events'];
  BEGIN
    PERFORM set_config('request.jwt.claims', json_build_object('sub', s, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', s::text, true);
    FOREACH q IN ARRAY qs LOOP
      BEGIN EXECUTE 'SELECT (' || q || ')::boolean::text' INTO r USING s, e, l, a, pa; RAISE EXCEPTION 'R:%', coalesce(r, 'null');
      EXCEPTION WHEN OTHERS THEN
        o := o || CASE WHEN SQLERRM = 'R:true' THEN '1' WHEN SQLERRM = 'R:false' THEN '0' WHEN SQLERRM = 'R:null' THEN 'n'
                       WHEN SQLSTATE = '42501' THEN 'x' ELSE 'e' END;
        IF SQLERRM NOT LIKE 'R:%' AND SQLSTATE <> '42501' THEN INSERT INTO pg_temp.s16_errs VALUES (array_position(qs, q), left(SQLERRM, 45)); END IF;
      END;
    END LOOP;
    o := o || ' rules ';
    FOREACH q IN ARRAY ps LOOP
      BEGIN EXECUTE 'SET LOCAL ROLE authenticated'; EXECUTE 'SELECT count(*)::text FROM public.' || q || ' WHERE id = ANY($1)' INTO r
              USING (SELECT array_agg(x::uuid) FROM unnest(string_to_array(current_setting('s16.fx'), ',')) x);
        RAISE EXCEPTION 'R:%', r;
      EXCEPTION WHEN OTHERS THEN o := o || CASE WHEN SQLERRM LIKE 'R:%' THEN substr(SQLERRM, 3) ELSE 'e' END; END;
    END LOOP;
    PERFORM set_config('request.jwt.claims', '', true); PERFORM set_config('request.jwt.claim.sub', '', true);
    RETURN o;
  END $ev$;
  CREATE FUNCTION pg_temp.s16_matrix(s uuid, e uuid) RETURNS text LANGUAGE plpgsql AS $mx$
  DECLARE o text := ''; i int; lab text[] := ARRAY['none','link-active','link-ended','link-expired','link-future','mem-current','mem-revoked','mem-expired','mem-future'];
    ar uuid := '916253fd-9de1-4874-83b0-0c6fe96c1b96';
  BEGIN
    FOR i IN 1..9 LOOP
      DELETE FROM public.entity_user_access WHERE user_id = s; DELETE FROM public.entity_user_memberships WHERE user_id = s;
      IF i = 2 THEN INSERT INTO public.entity_user_access(user_id, entity_id, access_type, is_active, start_date) VALUES (s, e, 'primary_user', true, now() - interval '5 day');
      ELSIF i = 3 THEN INSERT INTO public.entity_user_access(user_id, entity_id, access_type, is_active, start_date, end_date) VALUES (s, e, 'primary_user', false, now() - interval '5 day', now() - interval '1 day');
      ELSIF i = 4 THEN INSERT INTO public.entity_user_access(user_id, entity_id, access_type, is_active, start_date, end_date) VALUES (s, e, 'primary_user', true, now() - interval '5 day', now() - interval '2 day');
      ELSIF i = 5 THEN INSERT INTO public.entity_user_access(user_id, entity_id, access_type, is_active, start_date) VALUES (s, e, 'primary_user', true, now() + interval '5 day');
      ELSIF i = 6 THEN INSERT INTO public.entity_user_memberships(user_id, entity_id, membership_role_id, status, effective_from) VALUES (s, e, ar, 'APPROVED', now() - interval '5 day');
      ELSIF i = 7 THEN INSERT INTO public.entity_user_memberships(user_id, entity_id, membership_role_id, status, effective_from, effective_to, revoked_at) VALUES (s, e, ar, 'REVOKED', now() - interval '5 day', now() - interval '1 day', now() - interval '1 day');
      ELSIF i = 8 THEN INSERT INTO public.entity_user_memberships(user_id, entity_id, membership_role_id, status, effective_from, effective_to) VALUES (s, e, ar, 'APPROVED', now() - interval '5 day', now() - interval '2 day');
      ELSIF i = 9 THEN INSERT INTO public.entity_user_memberships(user_id, entity_id, membership_role_id, status, effective_from) VALUES (s, e, ar, 'APPROVED', now() + interval '5 day');
      END IF;
      o := o || ' / ' || lab[i] || '=' || pg_temp.s16_eval(s, e);
    END LOOP;
    DELETE FROM public.entity_user_access WHERE user_id = s; DELETE FROM public.entity_user_memberships WHERE user_id = s;
    -- Officer and Super Administrator branches use existing synthetic QA staff only (no genuine account):
    -- officer without a regulator, the same officer scoped to the institution's regulator, and the QA
    -- approver made Super Administrator for the length of this cancelled statement.
    o := o || ' / officer-unscoped=' || pg_temp.s16_eval('2a300cbb-81a2-4d18-8409-6840dc462876', e);
    UPDATE public.profiles SET regulator_id = (public.sec_entity_regulators(e))[1] WHERE id = '2a300cbb-81a2-4d18-8409-6840dc462876';
    o := o || ' / officer-scoped=' || pg_temp.s16_eval('2a300cbb-81a2-4d18-8409-6840dc462876', e);
    UPDATE public.profiles SET regulator_id = NULL WHERE id = '2a300cbb-81a2-4d18-8409-6840dc462876';
    INSERT INTO public.user_roles (user_id, role) VALUES ('117aeb12-1313-46e1-a809-6e6e89c8f165', 'super_admin');
    o := o || ' / superadmin=' || pg_temp.s16_eval('117aeb12-1313-46e1-a809-6e6e89c8f165', e);
    DELETE FROM public.user_roles WHERE user_id = '117aeb12-1313-46e1-a809-6e6e89c8f165' AND role = 'super_admin';
    RETURN o;
  END $mx$;
  DECLARE fx uuid[] := ARRAY[gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid()]; n int;
    a uuid := 'f964efe5-6049-4dc7-bfdf-a7cd9b15771a'; pa uuid := 'c9130446-49c4-48a9-8989-2c17abb96c91';
  BEGIN
    BEGIN INSERT INTO public.prudential_action_responses(id, action_id, kind, narrative) VALUES (fx[1], pa, 'entity_response', 'QA S16 fixture'); EXCEPTION WHEN OTHERS THEN res := res || ' FX1:' || left(SQLERRM, 60); END;
    BEGIN INSERT INTO public.legacy_supervisory_plans(id, entity_id) VALUES (fx[2], e); INSERT INTO public.legacy_supervisory_plan_actions(id, plan_id, title, due_date) VALUES (fx[3], fx[2], 'QA S16 fixture', current_date); EXCEPTION WHEN OTHERS THEN res := res || ' FX2:' || left(SQLERRM, 60); END;
    BEGIN INSERT INTO public.post_license_acknowledgements(id, application_id, entity_id, acknowledgement_reference, notification_kind) VALUES (fx[4], a, e, 'QA-S16-ACK', 'acknowledgement'); EXCEPTION WHEN OTHERS THEN res := res || ' FX4:' || left(SQLERRM, 60); END;
    BEGIN INSERT INTO public.post_license_effects(id, application_id, entity_id, effect_kind, state) VALUES (fx[5], a, e, 'QA_S16', 'APPLIED'); EXCEPTION WHEN OTHERS THEN res := res || ' FX5:' || left(SQLERRM, 60); END;
    BEGIN INSERT INTO public.regulated_establishments(id, entity_id, establishment_type, establishment_reference, name, status) VALUES (fx[6], e, 'BRANCH', 'QA-S16-EST', 'QA S16 fixture branch', 'ACTIVE');
          INSERT INTO public.regulated_establishment_events(id, establishment_id, event_type) VALUES (fx[7], fx[6], 'OPENED'); EXCEPTION WHEN OTHERS THEN res := res || ' FX6:' || left(SQLERRM, 60); END;
    PERFORM set_config('s16.fx', array_to_string(fx || (SELECT array_agg(id) FROM public.prudential_action_events WHERE action_id = pa), ','), true);
  END;
  res := res || ' LIVE' || pg_temp.s16_matrix(s, e);
  res := res || ' || ERRORS ' || COALESCE((SELECT string_agg(DISTINCT i || ':' || m, '; ') FROM pg_temp.s16_errs), 'none');
  RAISE EXCEPTION 'ROLLED BACK. %', res;
END $harness$;
