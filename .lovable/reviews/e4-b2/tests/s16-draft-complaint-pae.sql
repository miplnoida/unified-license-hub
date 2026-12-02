-- S16 third cancelled run: application_draft_save and finalize_complaint_with_attachments with working
-- fixtures, the entity derivation used by create_application_draft, and the pae_read rule expression.
DO $harness$
DECLARE res text := ''; bad text := '';
 s uuid := '63f05552-b081-41a8-bac5-0dc3666e4fc9';
 e uuid := 'c25f633d-2b01-4e80-9b7d-0aa5a48c6402';
 a uuid := 'f964efe5-6049-4dc7-bfdf-a7cd9b15771a'; pa uuid := 'c9130446-49c4-48a9-8989-2c17abb96c91';
 fx uuid[] := ARRAY[gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid(), gen_random_uuid()];
 cols text;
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
     'public.finalize_complaint_with_attachments($4,''{}''::uuid[]) IS NOT NULL',
     '(SELECT m.entity_id FROM public.entity_user_memberships m JOIN public.licensees l ON l.id = m.entity_id WHERE m.user_id = $1 AND m.status = ''APPROVED'' AND l.merged_into_entity_id IS NULL ORDER BY m.approved_at DESC NULLS LAST LIMIT 1) = $2',
     '(SELECT m.entity_id FROM public.entity_user_memberships m JOIN public.licensees l ON l.id = m.entity_id WHERE (m.user_id = $1 AND m.status = ''APPROVED'' AND l.merged_into_entity_id IS NULL) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to) ORDER BY m.approved_at DESC NULLS LAST LIMIT 1) = $2',
     '(SELECT count(*) FROM public.prudential_action_events WHERE action_id = ''c9130446-49c4-48a9-8989-2c17abb96c91'' AND (' || (SELECT qual FROM pg_policies WHERE schemaname = 'public' AND policyname = 'pae_read') || ')) = 3'];
  BEGIN
    PERFORM set_config('request.jwt.claims', json_build_object('sub', s, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', s::text, true);
    FOREACH q IN ARRAY qs LOOP
      BEGIN EXECUTE 'SELECT (' || q || ')::boolean::text' INTO r USING s, e, ids[1], ids[2]; RAISE EXCEPTION 'R:%', coalesce(r, 'null');
      EXCEPTION WHEN OTHERS THEN
        o := o || CASE WHEN SQLERRM = 'R:true' THEN '1' WHEN SQLERRM = 'R:false' THEN '0' WHEN SQLERRM = 'R:null' THEN 'n'
                       WHEN SQLERRM ~ 'FORBIDDEN|NOT_AUTHORIZED' THEN 'x' ELSE '[' || left(SQLERRM, 30) || ']' END;
      END;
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
  BEGIN SET LOCAL session_replication_role = replica; EXCEPTION WHEN OTHERS THEN res := res || ' triggers-off=no'; END;
  BEGIN
    SELECT string_agg(quote_ident(attname), ', ') INTO cols FROM pg_attribute WHERE attrelid = 'public.applications'::regclass AND attnum > 0 AND NOT attisdropped AND attgenerated = '';
    EXECUTE 'INSERT INTO public.applications (' || cols || ') SELECT ' || cols || ' FROM jsonb_populate_record(NULL::public.applications, $1)'
      USING (SELECT to_jsonb(x) FROM public.applications x WHERE x.id = a) || jsonb_build_object('id', fx[1], 'application_number', 'QA-S16-DRAFT', 'status', 'draft', 'submitted_at', NULL, 'data', '{}'::jsonb);
  EXCEPTION WHEN OTHERS THEN res := res || ' FXA:' || left(SQLERRM, 70); END;
  BEGIN
    SELECT string_agg(quote_ident(attname), ', ') INTO cols FROM pg_attribute WHERE attrelid = 'public.complaints'::regclass AND attnum > 0 AND NOT attisdropped AND attgenerated = '';
    EXECUTE 'INSERT INTO public.complaints (' || cols || ') SELECT ' || cols || ' FROM jsonb_populate_record(NULL::public.complaints, $1)'
      USING (SELECT to_jsonb(x) FROM public.complaints x WHERE x.email ILIKE '%@qa.olras.invalid' ORDER BY x.created_at DESC LIMIT 1) || jsonb_build_object('id', fx[2], 'complaint_number', 'QA-S16-CMP', 'licensee_id', e, 'idempotency_key', NULL, 'complainant_id', NULL);
  EXCEPTION WHEN OTHERS THEN res := res || ' FXC:' || left(SQLERRM, 70); END;
  BEGIN SET LOCAL session_replication_role = origin; EXCEPTION WHEN OTHERS THEN NULL; END;
  PERFORM set_config('s16.fx', array_to_string(fx, ','), true);
  res := res || ' BEFORE' || pg_temp.s16_matrix(s, e);
  EXECUTE $h1$CREATE FUNCTION public.entity_link_current(_is_active boolean, _start timestamptz, _end timestamptz) RETURNS boolean LANGUAGE sql STABLE SET search_path TO 'public' AS $fn$ SELECT COALESCE(_is_active, false) AND (_start IS NULL OR _start <= now()) AND (_end IS NULL OR _end > now()); $fn$$h1$;
  EXECUTE $h2$CREATE FUNCTION public.entity_membership_current(_status text, _from timestamptz, _to timestamptz) RETURNS boolean LANGUAGE sql STABLE SET search_path TO 'public' AS $fn$ SELECT upper(COALESCE(_status, '')) = 'APPROVED' AND (_from IS NULL OR _from <= now()) AND (_to IS NULL OR _to > now()); $fn$$h2$;
  GRANT EXECUTE ON FUNCTION public.entity_link_current(boolean, timestamptz, timestamptz), public.entity_membership_current(text, timestamptz, timestamptz) TO authenticated, anon, service_role;
  bad := bad || pg_temp.s16f('application_draft_save', '8eb09214b19de54b2434b82b087497e5', ARRAY[$c1$M|m.|m.user_id = v_uid AND m.status = 'APPROVED' AND m.entity_id = v_app.entity_id$c1$]);
  bad := bad || pg_temp.s16f('finalize_complaint_with_attachments', 'f0414f12738b47618a843fdbfdd59b6a', ARRAY[$c21$L|eua.|eua.user_id = v_uid AND eua.entity_id = v_complaint.licensee_id$c21$]);
  bad := bad || pg_temp.s16p('pae_read', 'prudential_action_events', 'f9851d908521ae039757699ed864a3e9', ARRAY[$c32$R||.user_id = auth.uid())=>.user_id = auth.uid()) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)$c32$]);
  res := res || ' || APPLIED mismatch=[' || bad || '] || AFTER' || pg_temp.s16_matrix(s, e);
  RAISE EXCEPTION 'ROLLED BACK. %', res;
END $harness$;
