DO $harness$
DECLARE res text := ''; bad text := '';
 s uuid := '63f05552-b081-41a8-bac5-0dc3666e4fc9';   -- qa-s12-probe-1 (applicant, no institution)
 e uuid := 'c25f633d-2b01-4e80-9b7d-0aa5a48c6402';   -- QA-E3 Registration Applicant Ltd
BEGIN
  SET LOCAL lock_timeout = '3s';

  CREATE TEMP TABLE s16_errs (i int, m text);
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
  res := res || ' BEFORE' || pg_temp.s16_matrix(s, e);
  EXECUTE $h1$CREATE FUNCTION public.entity_link_current(_is_active boolean, _start timestamptz, _end timestamptz) RETURNS boolean LANGUAGE sql STABLE SET search_path TO 'public' AS $fn$ SELECT COALESCE(_is_active, false) AND (_start IS NULL OR _start <= now()) AND (_end IS NULL OR _end > now()); $fn$$h1$;
  EXECUTE $h2$CREATE FUNCTION public.entity_membership_current(_status text, _from timestamptz, _to timestamptz) RETURNS boolean LANGUAGE sql STABLE SET search_path TO 'public' AS $fn$ SELECT upper(COALESCE(_status, '')) = 'APPROVED' AND (_from IS NULL OR _from <= now()) AND (_to IS NULL OR _to > now()); $fn$$h2$;
  GRANT EXECUTE ON FUNCTION public.entity_link_current(boolean, timestamptz, timestamptz), public.entity_membership_current(text, timestamptz, timestamptz) TO authenticated, anon, service_role;
  bad := bad || pg_temp.s16f('application_draft_save', '8eb09214b19de54b2434b82b087497e5', ARRAY[$c1$M|m.|m.user_id = v_uid AND m.status = 'APPROVED' AND m.entity_id = v_app.entity_id$c1$]);
  bad := bad || pg_temp.s16f('can_access_review_entity', 'db32bd8eceeeac01a1fc72353e31c8b9', ARRAY[$c2$L|eua.|eua.entity_id = r.entity_id AND eua.user_id = _user_id$c2$]);
  bad := bad || pg_temp.s16f('can_read_fp_licensee', 'f3ae72992735e0a5bf53c84918d6237e', ARRAY[$c3$L|eua.|eua.entity_id=_licensee_id AND eua.user_id=_user$c3$]);
  bad := bad || pg_temp.s16f('can_read_license', '32d99d64bf1d1c256dc1ef57f0b196bd', ARRAY[$c4$L|ea.|ea.user_id = _user AND ea.entity_id = lic_entity AND ea.is_active = true AND (ea.end_date IS NULL OR ea.end_date >= CURRENT_DATE)$c4$]);
  bad := bad || pg_temp.s16f('can_read_prudential_entity', 'ffd27e7b3937d01fa8b4d50daf184320', ARRAY[$c5$L|eua.|eua.entity_id=_entity_id AND eua.user_id=_user$c5$]);
  bad := bad || pg_temp.s16f('can_read_return_filed_row', '78ec79f7a74a41b92348170a00fc8646', ARRAY[$c6$L|eua.|eua.user_id = _user_id AND eua.is_active = true AND (eua.end_date IS NULL OR eua.end_date > now()) AND eua.entity_id = ANY (ARRAY[_entity_id, _on_behalf_of_licensee_id])$c6$]);
  bad := bad || pg_temp.s16f('compliance_return_can_file', '6752da630908ae5ddce5d3c25f1f98e3', ARRAY[$c7$L|a.|a.user_id = _user_id$c7$, $c8$M|m.|m.user_id = _user_id$c8$, $c9$L|a.|a.user_id = _user_id AND a.entity_id = _on_behalf_of$c9$, $c10$M|m.|m.user_id = _user_id AND m.entity_id = _on_behalf_of$c10$]);
  bad := bad || pg_temp.s16f('create_application_draft', 'e29022790bfef2b387bac2a43b55b6e6', ARRAY[$c11$M|m.|m.user_id = v_uid AND m.status = 'APPROVED' AND l.merged_into_entity_id IS NULL$c11$, $c12$M|m.|m.user_id = v_uid AND m.entity_id = e.id AND m.status = 'APPROVED'$c12$]);
  bad := bad || pg_temp.s16f('entity_access_is_member', '63da1a3d96add1cbbb6b15e1822d83e2', ARRAY[$c13$M|m.|m.user_id = _uid AND m.entity_id = _entity AND m.status = 'APPROVED' AND (m.effective_to IS NULL OR m.effective_to > now()) AND (NOT _primary_only OR r.is_primary_representative)$c13$]);
  bad := bad || pg_temp.s16f('entity_external_read_access', '8df928a75dfbabb955d05fb3e163f213', ARRAY[$c14$L|ea.|ea.user_id = _user_id AND ea.entity_id = _entity_id AND ea.is_active = true AND (ea.end_date IS NULL OR ea.end_date >= CURRENT_DATE)$c14$]);
  bad := bad || pg_temp.s16f('entity_license_entitlements', 'bc6eaaa6c77214200e3df7405477f6b6', ARRAY[$c15$M|m.|target_licensee_id IS NULL AND m.user_id = v_uid AND m.status = 'APPROVED'$c15$]);
  bad := bad || pg_temp.s16f('entity_membership_capability', 'ab4ac2fe714def787855c652a59947c7', ARRAY[$c16$M|m.|m.user_id = _user_id AND m.entity_id = _entity_id AND m.status = 'APPROVED' AND (m.effective_to IS NULL OR m.effective_to > now()) AND (p.capability = n.cap OR r.is_primary_representative)$c16$]);
  bad := bad || pg_temp.s16f('entity_self_profile', '1b4258195d655efb18106eebc1289614', ARRAY[$c17$M|m.|m.user_id = auth.uid() AND m.entity_id = _entity_id AND m.status = 'APPROVED' AND (m.effective_to IS NULL OR m.effective_to > now())$c17$]);
  bad := bad || pg_temp.s16f('entity_structure_can_view', '1db9be2ec68e56b4e7b4ef6e539e41f4', ARRAY[$c18$M|m.|m.user_id = v_uid AND m.entity_id = _entity_id AND m.status = 'APPROVED'$c18$]);
  bad := bad || pg_temp.s16f('entity_structure_overview', '89a5dd658d2c9393ca7b364be26a1ecd', ARRAY[$c19$M|m.|m.user_id = v_uid AND m.entity_id = _entity_id AND m.status = 'APPROVED'$c19$]);
  bad := bad || pg_temp.s16f('external_user_entity_ids', 'b6d65b2a11d80c35b518b07a127d78e4', ARRAY[$c20$L||user_id = _user_id AND is_active = true AND entity_id IS NOT NULL$c20$]);
  bad := bad || pg_temp.s16f('finalize_complaint_with_attachments', 'f0414f12738b47618a843fdbfdd59b6a', ARRAY[$c21$L|eua.|eua.user_id = v_uid AND eua.entity_id = v_complaint.licensee_id$c21$]);
  bad := bad || pg_temp.s16f('is_primary_user_of', '7475e1c3f98b35e383b34daddf81478b', ARRAY[$c22$L||entity_id = _entity_id AND user_id = _user_id AND access_type = 'primary_user' AND is_active = true$c22$]);
  bad := bad || pg_temp.s16f('is_prudential_action_entity_user', 'd691fc9ab61277c716f90f12af8e7449', ARRAY[$c23$L|eua.|eua.entity_id = a.entity_id AND eua.user_id = _user$c23$]);
  bad := bad || pg_temp.s16f('post_license_fp_overview', '1880e59dc21ba177ad0b68dcd7ddbf3f', ARRAY[$c24$M|m.|m.entity_id = v_app.entity_id AND m.user_id = v_uid AND m.status = 'APPROVED'$c24$]);
  bad := bad || pg_temp.s16f('prudential_visible_entities', '10bae11c021ace8c70c9322315dd427f', ARRAY[$c25$L|eua.|eua.entity_id = l.id AND eua.user_id = _user$c25$]);
  bad := bad || pg_temp.s16f('sec_user_memberships', '2c317dbcc782841128681985f594ae14', ARRAY[$c26$M|m.|m.user_id = _user_id AND m.status = 'APPROVED' AND (m.effective_from IS NULL OR m.effective_from <= now()) AND (m.effective_to IS NULL OR m.effective_to > now())$c26$]);
  bad := bad || pg_temp.s16f('set_application_establishment_target', '2a13e9f06230f93f3ec526ac72b7a24e', ARRAY[$c27$M|m.|m.entity_id = v_app.entity_id AND m.user_id = v_uid AND m.status = 'APPROVED'$c27$]);
  bad := bad || pg_temp.s16f('wb_entity_member', '5d7dd9d91d9521dba347bfd8775a9430', ARRAY[$c28$M|m.|m.entity_id = _entity_id AND m.user_id = auth.uid() AND upper(COALESCE(m.status,'')) = 'APPROVED'$c28$]);
  bad := bad || pg_temp.s16f('wb_membership_capability', 'd4a18e0e82812a4698e9636c12ff67e1', ARRAY[$c29$M|m.|m.entity_id = _entity_id AND m.user_id = auth.uid() AND upper(COALESCE(m.status,'')) = 'APPROVED' AND c.capability = _capability$c29$]);
  bad := bad || pg_temp.s16f('withdraw_application', '1916c7a34ae9109351415d2c6e6f16ba', ARRAY[$c30$M|m.|m.entity_id = v_app.entity_id AND m.user_id = v_uid AND m.status = 'APPROVED'$c30$]);
  bad := bad || pg_temp.s16p('par_read', 'prudential_action_responses', 'cd9ae713647f3460a3b52cb2c7e54044', ARRAY[$c31$R||.user_id = auth.uid())=>.user_id = auth.uid()) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)$c31$]);
  bad := bad || pg_temp.s16p('pae_read', 'prudential_action_events', 'f9851d908521ae039757699ed864a3e9', ARRAY[$c32$R||.user_id = auth.uid())=>.user_id = auth.uid()) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)$c32$]);
  bad := bad || pg_temp.s16p('supervisory plans entity read', 'legacy_supervisory_plans', '99045e0007239fb2c59fe74aa3ce1db4', ARRAY[$c33$R||(eua.is_active = tru=>public.entity_link_current(eua.is_active, eua.start_date, eua.end_dat$c33$]);
  bad := bad || pg_temp.s16p('supervisory actions entity read', 'legacy_supervisory_plan_actions', '8dd3639bd162d64d10c259282eb6caf0', ARRAY[$c34$R||(eua.is_active = tru=>public.entity_link_current(eua.is_active, eua.start_date, eua.end_dat$c34$]);
  bad := bad || pg_temp.s16p('acknowledgements readable by staff and the filing entity', 'post_license_acknowledgements', 'f197dae2017105a53b3b1208841b1f81', ARRAY[$c35$R||(m.status = 'APPROVED'::text=>public.entity_membership_current(m.status, m.effective_from, m.effective_to$c35$]);
  bad := bad || pg_temp.s16p('effect ledger readable by staff and the filing entity', 'post_license_effects', '1e36224faa5aa9fbc190de38f8443772', ARRAY[$c36$R||(m.status = 'APPROVED'::text=>public.entity_membership_current(m.status, m.effective_from, m.effective_to$c36$]);
  bad := bad || pg_temp.s16p('establishments readable by staff and owning entity', 'regulated_establishments', '33b9f024d2c6dac5e07679d25d142058', ARRAY[$c37$R||(m.status = 'APPROVED'::text=>public.entity_membership_current(m.status, m.effective_from, m.effective_to$c37$]);
  bad := bad || pg_temp.s16p('establishment events readable by staff and owning entity', 'regulated_establishment_events', 'c25c0e77e704864daaedde305af994d3', ARRAY[$c38$R||(m.status = 'APPROVED'::text=>public.entity_membership_current(m.status, m.effective_from, m.effective_to$c38$]);
  BEGIN EXECUTE $st$ALTER POLICY "license_certificates holder read" ON storage.objects USING (((bucket_id = 'license-certificates'::text) AND (EXISTS ( SELECT 1 FROM ((licenses l JOIN licensees lic ON ((lic.license_id = l.id))) JOIN entity_user_access eua ON ((eua.entity_id = lic.id))) WHERE (((l.id)::text = split_part(objects.name, '/'::text, 1)) AND (eua.user_id = auth.uid()) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date))))))$st$; res := res || ' storage-rule=compiled';
  EXCEPTION WHEN OTHERS THEN res := res || ' storage-rule ERR ' || left(SQLERRM, 80); END;
  res := res || ' || APPLIED mismatch=[' || bad || '] || AFTER' || pg_temp.s16_matrix(s, e);
  res := res || ' || ERRORS ' || COALESCE((SELECT string_agg(DISTINCT i || ':' || m, '; ') FROM pg_temp.s16_errs), 'none');
  RAISE EXCEPTION 'ROLLED BACK. %', res;
END $harness$;
