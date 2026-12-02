-- S16 second cancelled run: the five routines the first matrix could not reach (fixtures were missing)
-- and the 8 read rules measured both as the signed-in user (row level) and as the rule expression
-- itself (expression level, nested tables not filtered). Nothing is kept.
DO $harness$
DECLARE res text := ''; bad text := '';
 s uuid := '63f05552-b081-41a8-bac5-0dc3666e4fc9';
 e uuid := 'c25f633d-2b01-4e80-9b7d-0aa5a48c6402';
 a uuid := 'f964efe5-6049-4dc7-bfdf-a7cd9b15771a'; pa uuid := 'c9130446-49c4-48a9-8989-2c17abb96c91';
 fx uuid[] := ARRAY[gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid()];
 cfg_tbl text; cfg uuid;
BEGIN
  SET LOCAL lock_timeout = '3s';
  CREATE FUNCTION pg_temp.s16w(v text, specs text[]) RETURNS text LANGUAGE plpgsql AS $w$
  DECLARE sp text; k text; a text; c text; pat text; nw text;
  BEGIN
    FOREACH sp IN ARRAY specs LOOP
      k := split_part(sp, '|', 1); a := split_part(sp, '|', 2); c := substr(sp, length(k) + length(a) + 3);
      IF k = 'R' THEN nw := split_part(c, '=>', 2); c := split_part(c, '=>', 1);
      ELSIF k = 'L' THEN nw := '(\&) AND public.entity_link_current(' || a || 'is_active, ' || a || 'start_date, ' || a || 'end_date)';
      ELSE nw := '(\&) AND public.entity_membership_current(' || a || 'status, ' || a || 'effective_from, ' || a || 'effective_to)'; END IF;
      pat := regexp_replace(regexp_replace(c, '([.()\[\]*+?|^$\\{}])', '\\\1', 'g'), '\s+', '\\s+', 'g');
      IF v !~ pat THEN RETURN NULL; END IF;
      v := regexp_replace(v, pat, nw);
    END LOOP;
    RETURN v;
  END $w$;
  CREATE FUNCTION pg_temp.s16f(n text, h text, specs text[]) RETURNS text LANGUAGE plpgsql AS $f$
  DECLARE v text := pg_temp.s16w(btrim(pg_get_functiondef(('public.' || n)::regproc), E' \n'), specs);
  BEGIN IF md5(v) = h THEN EXECUTE v; RETURN ''; END IF; RETURN ' ' || n; END $f$;
  CREATE FUNCTION pg_temp.s16p(n text, t text, h text, specs text[]) RETURNS text LANGUAGE plpgsql AS $p$
  DECLARE v text := 'ALTER POLICY "' || n || '" ON public.' || t || ' USING (' || pg_temp.s16w((SELECT qual FROM pg_policies WHERE schemaname = 'public' AND tablename = t AND policyname = n), specs) || ')';
  BEGIN IF md5(v) = h THEN EXECUTE v; RETURN ''; END IF; RETURN ' rule:' || t; END $p$;
  CREATE FUNCTION pg_temp.s16_eval(s uuid, e uuid) RETURNS text LANGUAGE plpgsql AS $ev$
  DECLARE q text; o text := ''; r text; ids uuid[] := (SELECT array_agg(x::uuid) FROM unnest(string_to_array(current_setting('s16.fx'), ',')) x);
    qs text[] := ARRAY[
     'public.application_draft_save($3,''{}''::jsonb) IS NOT NULL',
     '(public.create_application_draft(''QA S16'',''{}''::jsonb)).entity_id = $2',
     'public.can_access_review_entity($1,''return'',$4)',
     'public.finalize_complaint_with_attachments($5,''{}''::uuid[]) IS NOT NULL',
     'EXISTS (SELECT 1 FROM public.entity_license_entitlements(NULL) x WHERE x.licensee_id = $2)'];
    ps text[] := ARRAY['prudential_action_responses|par_read','prudential_action_events|pae_read','legacy_supervisory_plans|supervisory plans entity read',
     'legacy_supervisory_plan_actions|supervisory actions entity read','post_license_acknowledgements|acknowledgements readable by staff and the filing entity',
     'post_license_effects|effect ledger readable by staff and the filing entity','regulated_establishments|establishments readable by staff and owning entity',
     'regulated_establishment_events|establishment events readable by staff and owning entity'];
  BEGIN
    PERFORM set_config('request.jwt.claims', json_build_object('sub', s, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', s::text, true);
    FOREACH q IN ARRAY qs LOOP
      BEGIN EXECUTE 'SELECT (' || q || ')::boolean::text' INTO r USING s, e, ids[8], ids[9], ids[10]; RAISE EXCEPTION 'R:%', coalesce(r, 'null');
      EXCEPTION WHEN OTHERS THEN
        o := o || CASE WHEN SQLERRM = 'R:true' THEN '1' WHEN SQLERRM = 'R:false' THEN '0' WHEN SQLERRM = 'R:null' THEN 'n'
                       WHEN SQLERRM ~ 'FORBIDDEN|NOT_AUTHORIZED' THEN 'x' ELSE '[' || left(SQLERRM, 34) || ']' END;
      END;
    END LOOP;
    o := o || ' expr ';
    FOREACH q IN ARRAY ps LOOP
      BEGIN EXECUTE 'SELECT count(*)::text FROM public.' || split_part(q, '|', 1) || ' WHERE id = ANY($1) AND ('
              || (SELECT qual FROM pg_policies WHERE schemaname = 'public' AND tablename = split_part(q, '|', 1) AND policyname = split_part(q, '|', 2)) || ')' INTO r USING ids;
        o := o || r;
      EXCEPTION WHEN OTHERS THEN o := o || 'e'; END;
    END LOOP;
    o := o || ' rows ';
    FOREACH q IN ARRAY ps LOOP
      BEGIN EXECUTE 'SET LOCAL ROLE authenticated'; EXECUTE 'SELECT count(*)::text FROM public.' || split_part(q, '|', 1) || ' WHERE id = ANY($1)' INTO r USING ids;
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
    o := o || ' / officer=' || pg_temp.s16_eval('2a300cbb-81a2-4d18-8409-6840dc462876', e) || ' / superadmin=' || pg_temp.s16_eval('f26c4940-d64a-4734-bc79-04cc37567b2d', e);
    RETURN o;
  END $mx$;
  BEGIN SET LOCAL session_replication_role = replica; res := res || ' triggers-off=yes'; EXCEPTION WHEN OTHERS THEN res := res || ' triggers-off=no'; END;
  BEGIN INSERT INTO public.prudential_action_responses(id, action_id, kind, narrative) VALUES (fx[1], pa, 'entity_response', 'QA S16 fixture'); EXCEPTION WHEN OTHERS THEN res := res || ' FX1:' || left(SQLERRM, 50); END;
  BEGIN INSERT INTO public.legacy_supervisory_plans(id, entity_id) VALUES (fx[2], e); INSERT INTO public.legacy_supervisory_plan_actions(id, plan_id, title, due_date) VALUES (fx[3], fx[2], 'QA S16 fixture', current_date); EXCEPTION WHEN OTHERS THEN res := res || ' FX2:' || left(SQLERRM, 50); END;
  BEGIN INSERT INTO public.post_license_acknowledgements(id, application_id, entity_id, acknowledgement_reference, notification_kind) VALUES (fx[4], a, e, 'QA-S16-ACK', 'acknowledgement'); EXCEPTION WHEN OTHERS THEN res := res || ' FX4:' || left(SQLERRM, 50); END;
  BEGIN INSERT INTO public.post_license_effects(id, application_id, entity_id, effect_kind, state) VALUES (fx[5], a, e, 'QA_S16', 'APPLIED'); EXCEPTION WHEN OTHERS THEN res := res || ' FX5:' || left(SQLERRM, 50); END;
  BEGIN INSERT INTO public.regulated_establishments(id, entity_id, establishment_type, establishment_reference, name, status) VALUES (fx[6], e, 'BRANCH', 'QA-S16-EST', 'QA S16 fixture branch', 'ACTIVE');
        INSERT INTO public.regulated_establishment_events(id, establishment_id, event_type) VALUES (fx[7], fx[6], 'OPENED'); EXCEPTION WHEN OTHERS THEN res := res || ' FX6:' || left(SQLERRM, 50); END;
  BEGIN INSERT INTO public.applications SELECT * FROM jsonb_populate_record(NULL::public.applications, (SELECT to_jsonb(x) FROM public.applications x WHERE x.id = a)
          || jsonb_build_object('id', fx[8], 'application_number', 'QA-S16-DRAFT', 'status', 'draft', 'submitted_at', NULL, 'data', '{}'::jsonb));
  EXCEPTION WHEN OTHERS THEN res := res || ' FX8:' || left(SQLERRM, 50); END;
  BEGIN
    SELECT c.confrelid::regclass::text INTO cfg_tbl FROM pg_constraint c JOIN pg_attribute t ON t.attrelid = c.conrelid AND t.attnum = c.conkey[1]
     WHERE c.conrelid = 'public.returns_filed'::regclass AND c.contype = 'f' AND t.attname = 'return_configuration_id';
    EXECUTE 'SELECT id FROM ' || cfg_tbl || ' LIMIT 1' INTO cfg;
    EXECUTE 'INSERT INTO public.returns_filed(id, entity_id, return_configuration_id, return_year, return_period, period_start_date, period_end_date) VALUES ($1, $2, $3, ''2026'', ''1'', ''2026-01-01'', ''2026-03-31'')' USING fx[9], e, cfg;
  EXCEPTION WHEN OTHERS THEN res := res || ' FX9:' || left(SQLERRM, 50); END;
  BEGIN INSERT INTO public.complaints SELECT * FROM jsonb_populate_record(NULL::public.complaints, (SELECT to_jsonb(x) FROM public.complaints x WHERE x.email ILIKE '%@qa.olras.invalid' ORDER BY x.created_at DESC LIMIT 1)
          || jsonb_build_object('id', fx[10], 'complaint_number', 'QA-S16-CMP', 'licensee_id', e, 'idempotency_key', NULL, 'complainant_id', NULL));
  EXCEPTION WHEN OTHERS THEN res := res || ' FX10:' || left(SQLERRM, 50); END;
  BEGIN SET LOCAL session_replication_role = origin; EXCEPTION WHEN OTHERS THEN NULL; END;
  PERFORM set_config('s16.fx', array_to_string(fx, ','), true);
  res := res || ' pae=' || (SELECT count(*) FROM public.prudential_action_events WHERE action_id = pa) || ' BEFORE' || pg_temp.s16_matrix(s, e);
  EXECUTE $h1$CREATE FUNCTION public.entity_link_current(_is_active boolean, _start timestamptz, _end timestamptz) RETURNS boolean LANGUAGE sql STABLE SET search_path TO 'public' AS $fn$ SELECT COALESCE(_is_active, false) AND (_start IS NULL OR _start <= now()) AND (_end IS NULL OR _end > now()); $fn$$h1$;
  EXECUTE $h2$CREATE FUNCTION public.entity_membership_current(_status text, _from timestamptz, _to timestamptz) RETURNS boolean LANGUAGE sql STABLE SET search_path TO 'public' AS $fn$ SELECT upper(COALESCE(_status, '')) = 'APPROVED' AND (_from IS NULL OR _from <= now()) AND (_to IS NULL OR _to > now()); $fn$$h2$;
  GRANT EXECUTE ON FUNCTION public.entity_link_current(boolean, timestamptz, timestamptz), public.entity_membership_current(text, timestamptz, timestamptz) TO authenticated, anon, service_role;
  bad := bad || pg_temp.s16f('application_draft_save', '8eb09214b19de54b2434b82b087497e5', ARRAY[$c1$M|m.|m.user_id = v_uid AND m.status = 'APPROVED' AND m.entity_id = v_app.entity_id$c1$]);
  bad := bad || pg_temp.s16f('can_access_review_entity', 'db32bd8eceeeac01a1fc72353e31c8b9', ARRAY[$c2$L|eua.|eua.entity_id = r.entity_id AND eua.user_id = _user_id$c2$]);
  bad := bad || pg_temp.s16f('create_application_draft', 'e29022790bfef2b387bac2a43b55b6e6', ARRAY[$c11$M|m.|m.user_id = v_uid AND m.status = 'APPROVED' AND l.merged_into_entity_id IS NULL$c11$, $c12$M|m.|m.user_id = v_uid AND m.entity_id = e.id AND m.status = 'APPROVED'$c12$]);
  bad := bad || pg_temp.s16f('entity_license_entitlements', 'bc6eaaa6c77214200e3df7405477f6b6', ARRAY[$c15$M|m.|target_licensee_id IS NULL AND m.user_id = v_uid AND m.status = 'APPROVED'$c15$]);
  bad := bad || pg_temp.s16f('finalize_complaint_with_attachments', 'f0414f12738b47618a843fdbfdd59b6a', ARRAY[$c21$L|eua.|eua.user_id = v_uid AND eua.entity_id = v_complaint.licensee_id$c21$]);
  bad := bad || pg_temp.s16p('par_read', 'prudential_action_responses', 'cd9ae713647f3460a3b52cb2c7e54044', ARRAY[$c31$R||.user_id = auth.uid())=>.user_id = auth.uid()) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)$c31$]);
  bad := bad || pg_temp.s16p('pae_read', 'prudential_action_events', 'f9851d908521ae039757699ed864a3e9', ARRAY[$c32$R||.user_id = auth.uid())=>.user_id = auth.uid()) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)$c32$]);
  bad := bad || pg_temp.s16p('supervisory plans entity read', 'legacy_supervisory_plans', '99045e0007239fb2c59fe74aa3ce1db4', ARRAY[$c33$R||(eua.is_active = tru=>public.entity_link_current(eua.is_active, eua.start_date, eua.end_dat$c33$]);
  bad := bad || pg_temp.s16p('supervisory actions entity read', 'legacy_supervisory_plan_actions', '8dd3639bd162d64d10c259282eb6caf0', ARRAY[$c34$R||(eua.is_active = tru=>public.entity_link_current(eua.is_active, eua.start_date, eua.end_dat$c34$]);
  bad := bad || pg_temp.s16p('acknowledgements readable by staff and the filing entity', 'post_license_acknowledgements', 'f197dae2017105a53b3b1208841b1f81', ARRAY[$c35$R||(m.status = 'APPROVED'::text=>public.entity_membership_current(m.status, m.effective_from, m.effective_to$c35$]);
  bad := bad || pg_temp.s16p('effect ledger readable by staff and the filing entity', 'post_license_effects', '1e36224faa5aa9fbc190de38f8443772', ARRAY[$c36$R||(m.status = 'APPROVED'::text=>public.entity_membership_current(m.status, m.effective_from, m.effective_to$c36$]);
  bad := bad || pg_temp.s16p('establishments readable by staff and owning entity', 'regulated_establishments', '33b9f024d2c6dac5e07679d25d142058', ARRAY[$c37$R||(m.status = 'APPROVED'::text=>public.entity_membership_current(m.status, m.effective_from, m.effective_to$c37$]);
  bad := bad || pg_temp.s16p('establishment events readable by staff and owning entity', 'regulated_establishment_events', 'c25c0e77e704864daaedde305af994d3', ARRAY[$c38$R||(m.status = 'APPROVED'::text=>public.entity_membership_current(m.status, m.effective_from, m.effective_to$c38$]);
  res := res || ' || APPLIED mismatch=[' || bad || '] || AFTER' || pg_temp.s16_matrix(s, e);
  RAISE EXCEPTION 'ROLLED BACK. %', res;
END $harness$;
