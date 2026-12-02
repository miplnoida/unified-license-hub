-- S16 fourth cancelled run + DEF-E4-24. Measures the routines and read rules the earlier runs could not
-- reach, as existing synthetic QA accounts only, before S16, after S16 and after DEF-E4-24. Nothing is kept.
DO $harness$
DECLARE res text := ''; bad text := ''; v text;
 s uuid := '63f05552-b081-41a8-bac5-0dc3666e4fc9'; c uuid := 'df197149-b864-42dc-8f3c-7e862baae263';
 o uuid := '2a300cbb-81a2-4d18-8409-6840dc462876'; ap uuid := '117aeb12-1313-46e1-a809-6e6e89c8f165';
 an uuid := '8adaeb3d-6efe-4efb-a716-482fb46ecdb7';
 e uuid := 'c25f633d-2b01-4e80-9b7d-0aa5a48c6402'; pe uuid := '525475d8-a58c-4bc9-8f25-92817f80b8ef';
 a uuid := 'f964efe5-6049-4dc7-bfdf-a7cd9b15771a'; pa uuid := 'c9130446-49c4-48a9-8989-2c17abb96c91';
 orole uuid := '745d7e65-6d87-4014-9b7f-0cc9d07d0054';
 fx uuid[] := ARRAY[gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid()];
 cmp uuid := gen_random_uuid(); rf uuid := gen_random_uuid(); cols text; rep boolean := true;
BEGIN
  SET LOCAL lock_timeout = '3s';
  CREATE TEMP TABLE s16_errs (i text, m text);
@@HELPERS@@  CREATE FUNCTION pg_temp.ev(u uuid, mode text, e uuid, cmp uuid, rf uuid) RETURNS text LANGUAGE plpgsql AS $ev$
  DECLARE q text; o text := ''; r text; t text; ql text; n int := 0;
    ids uuid[] := (SELECT array_agg(x::uuid) FROM unnest(string_to_array(current_setting('s16.fx'), ',')) x);
    qs text[] := CASE mode
      WHEN 'ent' THEN ARRAY['EXISTS (SELECT 1 FROM public.entity_license_entitlements(NULL))',
        'public.can_access_review_entity($1,''return'',$4)',
        'public.finalize_complaint_with_attachments($3,''{}''::uuid[]) IS NOT NULL']
      WHEN 'fin' THEN ARRAY['public.finalize_complaint_with_attachments($3,''{}''::uuid[]) IS NOT NULL']
      ELSE ARRAY['public.can_read_fp_licensee($1,$2)', 'public.can_read_prudential_entity($1,$2)',
        'EXISTS (SELECT 1 FROM public.prudential_visible_entities($1) x WHERE x.id = $2)'] END;
    ps text[] := ARRAY['prudential_action_responses','prudential_action_events','legacy_supervisory_plans','legacy_supervisory_plan_actions',
     'post_license_acknowledgements','post_license_effects','regulated_establishments','regulated_establishment_events'];
  BEGIN
    PERFORM set_config('request.jwt.claims', json_build_object('sub', u, 'role', CASE WHEN u IS NULL THEN 'anon' ELSE 'authenticated' END)::text, true);
    PERFORM set_config('request.jwt.claim.sub', COALESCE(u::text, ''), true);
    FOREACH q IN ARRAY qs LOOP
      n := n + 1;
      BEGIN EXECUTE 'SELECT (' || q || ')::boolean::text' INTO r USING u, e, cmp, rf; RAISE EXCEPTION 'R:%', coalesce(r, 'null');
      EXCEPTION WHEN OTHERS THEN
        o := o || CASE WHEN SQLERRM = 'R:true' THEN '1' WHEN SQLERRM = 'R:false' THEN '0' WHEN SQLERRM = 'R:null' THEN 'n'
                       WHEN SQLSTATE = '42501' THEN 'x' ELSE 'e' END;
        IF SQLERRM NOT LIKE 'R:%' AND SQLSTATE <> '42501' THEN INSERT INTO pg_temp.s16_errs VALUES (mode || n, left(SQLERRM, 60)); END IF;
      END;
    END LOOP;
    IF mode <> 'fin' THEN
      o := o || ' row:';
      FOREACH t IN ARRAY ps LOOP
        BEGIN EXECUTE 'SET LOCAL ROLE authenticated'; EXECUTE 'SELECT count(*)::text FROM public.' || t || ' WHERE id = ANY($1)' INTO r USING ids; RAISE EXCEPTION 'R:%', r;
        EXCEPTION WHEN OTHERS THEN o := o || CASE WHEN SQLERRM LIKE 'R:%' THEN substr(SQLERRM, 3) ELSE 'e' END || ','; END;
      END LOOP;
      o := o || ' expr:';
      FOREACH t IN ARRAY ps LOOP
        SELECT string_agg('(' || qual || ')', ' OR ') INTO ql FROM pg_policies WHERE schemaname = 'public' AND tablename = t AND cmd = 'SELECT';
        BEGIN EXECUTE 'SELECT count(*)::text FROM public.' || t || ' WHERE id = ANY($1) AND (' || ql || ')' INTO r USING ids;
          o := o || r || ',';
        EXCEPTION WHEN OTHERS THEN o := o || 'e,'; INSERT INTO pg_temp.s16_errs VALUES ('expr ' || t, left(SQLERRM, 60)); END;
      END LOOP;
    END IF;
    PERFORM set_config('request.jwt.claims', '', true); PERFORM set_config('request.jwt.claim.sub', '', true);
    RETURN o;
  END $ev$;
  CREATE FUNCTION pg_temp.mx(s uuid, mode text, e uuid, pe uuid, cmp uuid, rf uuid) RETURNS text LANGUAGE plpgsql AS $mx$
  DECLARE o text := ''; i int; x uuid; lab text[] := ARRAY['none','link-active','link-ended','link-expired','link-future','mem-current','mem-revoked','mem-expired','mem-future'];
    ar uuid := '916253fd-9de1-4874-83b0-0c6fe96c1b96'; at public.entity_access_type := CASE WHEN mode = 'staff' THEN 'employee' ELSE 'primary_user' END;
  BEGIN
    FOR i IN 1..(CASE WHEN mode = 'staff' THEN 5 ELSE 9 END) LOOP
      DELETE FROM public.entity_user_access WHERE user_id = s; DELETE FROM public.entity_user_memberships WHERE user_id = s;
      FOREACH x IN ARRAY (CASE WHEN mode = 'staff' THEN ARRAY[e, pe] ELSE ARRAY[e] END) LOOP
        IF i = 2 THEN INSERT INTO public.entity_user_access(user_id, entity_id, access_type, is_active, start_date) VALUES (s, x, at, true, now() - interval '5 day');
        ELSIF i = 3 THEN INSERT INTO public.entity_user_access(user_id, entity_id, access_type, is_active, start_date, end_date) VALUES (s, x, at, false, now() - interval '5 day', now() - interval '1 day');
        ELSIF i = 4 THEN INSERT INTO public.entity_user_access(user_id, entity_id, access_type, is_active, start_date, end_date) VALUES (s, x, at, true, now() - interval '5 day', now() - interval '2 day');
        ELSIF i = 5 THEN INSERT INTO public.entity_user_access(user_id, entity_id, access_type, is_active, start_date) VALUES (s, x, at, true, now() + interval '5 day');
        ELSIF i = 6 THEN INSERT INTO public.entity_user_memberships(user_id, entity_id, membership_role_id, status, effective_from) VALUES (s, x, ar, 'APPROVED', now() - interval '5 day');
        ELSIF i = 7 THEN INSERT INTO public.entity_user_memberships(user_id, entity_id, membership_role_id, status, effective_from, effective_to, revoked_at) VALUES (s, x, ar, 'REVOKED', now() - interval '5 day', now() - interval '1 day', now() - interval '1 day');
        ELSIF i = 8 THEN INSERT INTO public.entity_user_memberships(user_id, entity_id, membership_role_id, status, effective_from, effective_to) VALUES (s, x, ar, 'APPROVED', now() - interval '5 day', now() - interval '2 day');
        ELSIF i = 9 THEN INSERT INTO public.entity_user_memberships(user_id, entity_id, membership_role_id, status, effective_from) VALUES (s, x, ar, 'APPROVED', now() + interval '5 day');
        END IF;
      END LOOP;
      o := o || ' / ' || lab[i] || '=' || pg_temp.ev(s, mode, e, cmp, rf);
    END LOOP;
    DELETE FROM public.entity_user_access WHERE user_id = s; DELETE FROM public.entity_user_memberships WHERE user_id = s;
    RETURN o;
  END $mx$;
  -- fixtures (synthetic, cancelled with the statement)
  BEGIN SET LOCAL session_replication_role = replica; EXCEPTION WHEN OTHERS THEN rep := false; END;
  res := res || 'triggers-off=' || rep::text;
  BEGIN INSERT INTO public.prudential_action_responses(id, action_id, kind, narrative) VALUES (fx[1], pa, 'entity_response', 'QA S16 fixture'); EXCEPTION WHEN OTHERS THEN res := res || ' FX1:' || left(SQLERRM, 60); END;
  BEGIN INSERT INTO public.post_license_acknowledgements(id, application_id, entity_id, acknowledgement_reference, notification_kind) VALUES (fx[2], a, e, 'QA-S16-ACK', 'acknowledgement'); EXCEPTION WHEN OTHERS THEN res := res || ' FX2:' || left(SQLERRM, 60); END;
  BEGIN INSERT INTO public.post_license_effects(id, application_id, entity_id, effect_kind, state) VALUES (fx[3], a, e, 'QA_S16', 'APPLIED'); EXCEPTION WHEN OTHERS THEN res := res || ' FX3:' || left(SQLERRM, 60); END;
  BEGIN INSERT INTO public.regulated_establishments(id, entity_id, establishment_type, establishment_reference, name, status) VALUES (fx[4], e, 'BRANCH', 'QA-S16-EST', 'QA S16 fixture branch', 'ACTIVE');
        INSERT INTO public.regulated_establishment_events(id, establishment_id, event_type) VALUES (fx[5], fx[4], 'OPENED'); EXCEPTION WHEN OTHERS THEN res := res || ' FX4:' || left(SQLERRM, 60); END;
  BEGIN INSERT INTO public.returns_filed(id, entity_id, created_by, return_configuration_id, return_year, return_period, period_start_date, period_end_date)
        VALUES (rf, e, c, gen_random_uuid(), 2026, 'QA-S16', current_date - 30, current_date); EXCEPTION WHEN OTHERS THEN res := res || ' FXR:' || left(SQLERRM, 60); END;
  BEGIN
    SELECT string_agg(quote_ident(attname), ', ') INTO cols FROM pg_attribute WHERE attrelid = 'public.complaints'::regclass AND attnum > 0 AND NOT attisdropped AND attgenerated = '';
    EXECUTE 'INSERT INTO public.complaints (' || cols || ') SELECT ' || cols || ' FROM jsonb_populate_record(NULL::public.complaints, $1)'
      USING (SELECT to_jsonb(x) FROM public.complaints x WHERE x.email ILIKE '%@qa.olras.invalid' ORDER BY x.created_at DESC LIMIT 1)
            || jsonb_build_object('id', cmp, 'complaint_number', 'QA-S16-CMP', 'licensee_id', e, 'license_holder_id', e, 'idempotency_key', NULL, 'complainant_id', c, 'investigator_id', NULL, 'internal_created_by', NULL);
  EXCEPTION WHEN OTHERS THEN res := res || ' FXC:' || left(SQLERRM, 70); END;
  -- staff persona: the QA officer's role loses "view all" and gains plain "view" for the two modules, inside this cancelled statement only
  BEGIN
    DELETE FROM public.sec_role_permissions rp USING public.sec_permissions p, public.sec_modules m
     WHERE rp.permission_id = p.id AND p.module_id = m.id AND rp.role_id = orole AND m.key IN ('prudential_supervision', 'fit_and_proper') AND p.key = 'view_all_entities';
    INSERT INTO public.sec_role_permissions (role_id, permission_id)
      SELECT orole, p.id FROM public.sec_permissions p JOIN public.sec_modules m ON m.id = p.module_id
       WHERE m.key IN ('prudential_supervision', 'fit_and_proper') AND p.key = 'view'
         AND NOT EXISTS (SELECT 1 FROM public.sec_role_permissions x WHERE x.role_id = orole AND x.permission_id = p.id);
  EXCEPTION WHEN OTHERS THEN res := res || ' FXP:' || left(SQLERRM, 70); END;
  BEGIN SET LOCAL session_replication_role = origin; EXCEPTION WHEN OTHERS THEN NULL; END;
  PERFORM set_config('s16.fx', array_to_string(fx || COALESCE((SELECT array_agg(id) FROM public.prudential_action_events WHERE action_id = pa), '{}')
      || COALESCE((SELECT array_agg(id) FROM public.legacy_supervisory_plans WHERE entity_id = pe), '{}')
      || COALESCE((SELECT array_agg(x.id) FROM public.legacy_supervisory_plan_actions x JOIN public.legacy_supervisory_plans p ON p.id = x.plan_id WHERE p.entity_id = pe), '{}'), ','), true);
  res := res || ' staff-perms: pru.view=' || public.has_permission(o, 'prudential_supervision', 'view')::text || ' pru.all=' || public.has_permission(o, 'prudential_supervision', 'view_all_entities')::text
      || ' fp.view=' || public.has_permission(o, 'fit_and_proper', 'view')::text || ' fp.all=' || public.has_permission(o, 'fit_and_proper', 'view_all_entities')::text;
  res := res || ' || BEFORE ent' || pg_temp.mx(s, 'ent', e, pe, cmp, rf) || ' || BEFORE staff' || pg_temp.mx(o, 'staff', e, pe, cmp, rf)
      || ' || BEFORE complainant=' || pg_temp.ev(c, 'fin', e, cmp, rf);
@@H1@@@@LINES@@
  res := res || ' || S16 APPLIED mismatch=[' || bad || '] || AFTER ent' || pg_temp.mx(s, 'ent', e, pe, cmp, rf) || ' || AFTER staff' || pg_temp.mx(o, 'staff', e, pe, cmp, rf)
      || ' || AFTER complainant=' || pg_temp.ev(c, 'fin', e, cmp, rf);
  -- DEF-E4-24 on top of the S16 version
  v := pg_get_functiondef('public.finalize_complaint_with_attachments(uuid,uuid[])'::regprocedure);
  IF position(@@A1@@ in v) = 0 OR position(@@A2@@ in v) = 0 THEN RAISE EXCEPTION 'E4-24 ANCHOR MISSING'; END IF;
  EXECUTE replace(replace(v, @@A1@@, @@B1@@), @@A2@@, @@B2@@);
  res := res || ' || DEF-E4-24 APPLIED body=' || (SELECT md5(prosrc) FROM pg_proc WHERE oid = 'public.finalize_complaint_with_attachments(uuid,uuid[])'::regprocedure)
      || ' anon_can_call=' || has_function_privilege('anon', 'public.finalize_complaint_with_attachments(uuid,uuid[])', 'EXECUTE')::text
      || ' institution-user' || pg_temp.mx(s, 'fin', e, pe, cmp, rf)
      || ' / complainant=' || pg_temp.ev(c, 'fin', e, cmp, rf)
      || ' / signed-out=' || pg_temp.ev(NULL, 'fin', e, cmp, rf)
      || ' / analyst=' || pg_temp.ev(an, 'fin', e, cmp, rf) || ' (cmp.edit=' || public.has_permission(an, 'complaint_management', 'edit')::text || ')'
      || ' / officer-unscoped=' || pg_temp.ev(o, 'fin', e, cmp, rf) || ' (cmp.edit=' || public.has_permission(o, 'complaint_management', 'edit')::text || ')';
  UPDATE public.profiles SET regulator_id = (public.sec_entity_regulators(e))[1] WHERE id = o;
  res := res || ' / officer-scoped=' || pg_temp.ev(o, 'fin', e, cmp, rf);
  UPDATE public.complaints SET investigator_id = an WHERE id = cmp;
  res := res || ' / analyst-as-investigator=' || pg_temp.ev(an, 'fin', e, cmp, rf);
  res := res || ' / approver(legacy admin role)=' || pg_temp.ev(ap, 'fin', e, cmp, rf);
  INSERT INTO public.user_roles (user_id, role) VALUES (ap, 'super_admin');
  res := res || ' / synthetic-superadmin=' || pg_temp.ev(ap, 'fin', e, cmp, rf);
  res := res || ' || ERRORS ' || COALESCE((SELECT string_agg(DISTINCT i || ':' || m, '; ') FROM pg_temp.s16_errs), 'none');
  RAISE EXCEPTION 'ROLLED BACK. %', res;
END $harness$;
