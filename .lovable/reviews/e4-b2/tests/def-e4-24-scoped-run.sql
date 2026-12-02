-- DEF-E4-24 scoped correction: cancelled run with existing synthetic QA accounts only. Nothing is kept.
DO $harness$
DECLARE res text := ''; v text; cols text;
 s uuid := '63f05552-b081-41a8-bac5-0dc3666e4fc9';  -- qa-s12-probe-1 (applicant; used as institution user)
 c uuid := 'df197149-b864-42dc-8f3c-7e862baae263';  -- qa-s12-probe-2 (complainant)
 o uuid := '2a300cbb-81a2-4d18-8409-6840dc462876';  -- qa-e4-officer (complaint edit)
 ap uuid := '117aeb12-1313-46e1-a809-6e6e89c8f165'; -- qa-e4-approver (legacy admin role)
 an uuid := '8adaeb3d-6efe-4efb-a716-482fb46ecdb7'; -- qa-e4-analyst
 nx uuid := (SELECT id FROM public.profiles WHERE email = 'qa-s12-employee-2@qa.olras.invalid'); -- staff without complaint permission
 e uuid := 'c25f633d-2b01-4e80-9b7d-0aa5a48c6402';  -- QA-E3 Registration Applicant Ltd
 e2 uuid := '525475d8-a58c-4bc9-8f25-92817f80b8ef'; -- a second QA institution
 r1 uuid; r2 uuid; cmp uuid := gen_random_uuid(); cmp0 uuid := gen_random_uuid(); rfi uuid := gen_random_uuid(); lk uuid;
BEGIN
  SET LOCAL lock_timeout = '3s';
  CREATE FUNCTION pg_temp.ev(u uuid, k uuid) RETURNS text LANGUAGE plpgsql AS $ev$
  DECLARE r text;
  BEGIN
    PERFORM set_config('request.jwt.claims', json_build_object('sub', u, 'role', CASE WHEN u IS NULL THEN 'anon' ELSE 'authenticated' END)::text, true);
    PERFORM set_config('request.jwt.claim.sub', COALESCE(u::text, ''), true);
    BEGIN
      PERFORM public.finalize_complaint_with_attachments(k, '{}'::uuid[]); r := 'allowed';
    EXCEPTION WHEN OTHERS THEN r := CASE WHEN SQLSTATE = '42501' THEN 'refused(' || SQLERRM || ')' ELSE 'ERROR(' || left(SQLERRM, 50) || ')' END; END;
    PERFORM set_config('request.jwt.claims', '', true); PERFORM set_config('request.jwt.claim.sub', '', true);
    RETURN r;
  END $ev$;
  CREATE FUNCTION pg_temp.asadmin(u uuid, onoff boolean) RETURNS void LANGUAGE plpgsql AS $ad$
  BEGIN
    IF onoff THEN
      INSERT INTO public.user_roles (user_id, role) VALUES (u, 'super_admin') ON CONFLICT DO NOTHING;
      PERFORM set_config('request.jwt.claims', json_build_object('sub', u, 'role', 'authenticated')::text, true);
      PERFORM set_config('request.jwt.claim.sub', u::text, true);
    ELSE
      PERFORM set_config('request.jwt.claims', '', true); PERFORM set_config('request.jwt.claim.sub', '', true);
      DELETE FROM public.user_roles WHERE user_id = u AND role = 'super_admin';
    END IF;
  END $ad$;
  r1 := (public.sec_entity_regulators(e))[1];
  SELECT id INTO r2 FROM public.regulators WHERE id <> r1 ORDER BY id LIMIT 1;
  SELECT string_agg(quote_ident(attname), ', ') INTO cols FROM pg_attribute WHERE attrelid = 'public.complaints'::regclass AND attnum > 0 AND NOT attisdropped AND attgenerated = '';
  EXECUTE 'INSERT INTO public.complaints (' || cols || ') SELECT ' || cols || ' FROM jsonb_populate_record(NULL::public.complaints, $1)'
    USING (SELECT to_jsonb(x) FROM public.complaints x WHERE x.email ILIKE '%@qa.olras.invalid' ORDER BY x.created_at DESC LIMIT 1)
          || jsonb_build_object('id', cmp, 'complaint_number', 'QA-E424-CMP', 'regulator_id', r1, 'licensee_id', e, 'license_holder_id', e, 'idempotency_key', NULL, 'complainant_id', c, 'investigator_id', NULL, 'internal_created_by', NULL);
  EXECUTE 'INSERT INTO public.complaints (' || cols || ') SELECT ' || cols || ' FROM jsonb_populate_record(NULL::public.complaints, $1)'
    USING (SELECT to_jsonb(x) FROM public.complaints x WHERE x.email ILIKE '%@qa.olras.invalid' ORDER BY x.created_at DESC LIMIT 1)
          || jsonb_build_object('id', cmp0, 'complaint_number', 'QA-E424-CMP0', 'regulator_id', NULL, 'licensee_id', NULL, 'license_holder_id', NULL, 'idempotency_key', NULL, 'complainant_id', NULL, 'investigator_id', NULL, 'internal_created_by', o);
  res := 'fixture regulator=' || (r1 IS NOT NULL)::text || ' other=' || (r2 IS NOT NULL)::text
      || ' perms officer.edit=' || public.has_permission(o, 'complaint_management', 'edit')::text
      || ' analyst.view=' || public.has_permission(an, 'complaint_management', 'view')::text
      || ' approver.edit=' || public.has_permission(ap, 'complaint_management', 'edit')::text
      || ' approver.legacy_admin=' || public.has_role(ap, 'admin'::app_role)::text
      || ' clerk.edit=' || public.has_permission(nx, 'complaint_management', 'edit')::text || ' clerk.view=' || public.has_permission(nx, 'complaint_management', 'view')::text;
  res := res || ' || BEFORE complainant=' || pg_temp.ev(c, cmp) || ' approver=' || pg_temp.ev(ap, cmp);

  v := pg_get_functiondef('public.finalize_complaint_with_attachments(uuid,uuid[])'::regprocedure);
  IF position($a1$  ELSIF NOT (
    v_complaint.complainant_id = v_uid
    OR public.has_role(v_uid, 'admin'::app_role)
    OR public.has_role(v_uid, 'staff'::app_role)
    OR EXISTS (
      SELECT 1 FROM public.entity_user_access eua
       WHERE (eua.user_id = v_uid AND eua.entity_id = v_complaint.licensee_id) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)
    )
  ) THEN
$a1$ in v) = 0 OR position($a2$  SELECT id, regulator_id, complainant_id, licensee_id, intake_source
$a2$ in v) = 0 THEN RAISE EXCEPTION 'E4-24 ANCHOR MISSING'; END IF;
  EXECUTE replace(replace(v, $a1$  ELSIF NOT (
    v_complaint.complainant_id = v_uid
    OR public.has_role(v_uid, 'admin'::app_role)
    OR public.has_role(v_uid, 'staff'::app_role)
    OR EXISTS (
      SELECT 1 FROM public.entity_user_access eua
       WHERE (eua.user_id = v_uid AND eua.entity_id = v_complaint.licensee_id) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)
    )
  ) THEN
$a1$, $b1$  -- DEF-E4-24 (owner conditions, 2 Dec 2026). The role value "staff" never existed, and the legacy
  -- "admin" role alone no longer opens any complaint. A signed-in caller is accepted only as:
  --   1. the complainant of this complaint;
  --   2. a Super Administrator;
  --   3. internal staff inside the complaint's regulator scope who also investigate it, captured it,
  --      or may edit it within their complaint scope;
  --   4. an institution user with a current link to an institution that has an open information
  --      request or open representation invitation on this complaint. Belonging to the institution
  --      alone is not enough.
  -- The whole test is null-safe: an undecided result refuses.
  ELSIF NOT COALESCE(
    v_complaint.complainant_id IS NOT DISTINCT FROM v_uid
    OR public.is_super_admin(v_uid)
    OR (public.is_internal_staff(v_uid)
        AND CASE
              WHEN v_complaint.regulator_id IS NOT NULL
                THEN public.sec_actor_covers_regulators(v_uid, ARRAY[v_complaint.regulator_id])
              WHEN v_complaint.license_holder_id IS NOT NULL
                THEN public.sec_actor_covers_entity(v_uid, v_complaint.license_holder_id)
              ELSE v_complaint.internal_created_by IS NOT DISTINCT FROM v_uid
            END
        AND (
          (v_complaint.investigator_id IS NOT DISTINCT FROM v_uid
             AND public.has_permission(v_uid, 'complaint_management', 'view'))
          OR (v_complaint.internal_created_by IS NOT DISTINCT FROM v_uid
             AND public.has_permission(v_uid, 'complaint_management', 'create'))
          OR public.has_scoped_permission(v_uid, 'complaint_management', 'edit', v_complaint.id,
               v_complaint.license_holder_id,
               (SELECT l.sector_id FROM public.licensees l WHERE l.id = v_complaint.license_holder_id),
               v_complaint.complainant_id)))
    OR (NOT public.is_internal_staff(v_uid) AND EXISTS (
          SELECT 1 FROM public.entity_user_access eua
           WHERE eua.user_id = v_uid
             AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)
             AND (EXISTS (SELECT 1 FROM public.complaint_rfis r
                           WHERE r.complaint_id = v_complaint.id AND r.licensee_id = eua.entity_id
                             AND r.status = 'open' AND r.dispatched_at IS NOT NULL AND r.closed_at IS NULL)
               OR EXISTS (SELECT 1 FROM public.complaint_representations cr
                           WHERE cr.complaint_id = v_complaint.id AND cr.licensee_id = eua.entity_id
                             AND cr.status = 'OPEN' AND cr.closed_at IS NULL))))
  , false) THEN
$b1$), $a2$  SELECT id, regulator_id, complainant_id, licensee_id, intake_source
$a2$, $b2$  SELECT id, regulator_id, complainant_id, licensee_id, intake_source, investigator_id, internal_created_by, license_holder_id
$b2$);
  res := res || ' || APPLIED body=' || (SELECT md5(prosrc) FROM pg_proc WHERE oid = 'public.finalize_complaint_with_attachments(uuid,uuid[])'::regprocedure)
      || ' expected=70e23fe1d6f6745deffa6775ba96bdd3 anon_can_call=' || has_function_privilege('anon', 'public.finalize_complaint_with_attachments(uuid,uuid[])', 'EXECUTE')::text;

  res := res || ' || 1 complainant=' || pg_temp.ev(c, cmp) || ' / signed-out=' || pg_temp.ev(NULL, cmp)
      || ' / unrelated-applicant=' || pg_temp.ev(s, cmp);
  -- institution user
  INSERT INTO public.entity_user_access(user_id, entity_id, access_type, is_active, start_date) VALUES (s, e, 'secondary_contact', true, now() - interval '5 day') RETURNING id INTO lk;
  res := res || ' || 2 institution-user current-link-only=' || pg_temp.ev(s, cmp);
  SELECT string_agg(quote_ident(attname), ', ') INTO cols FROM pg_attribute WHERE attrelid = 'public.complaint_rfis'::regclass AND attnum > 0 AND NOT attisdropped AND attgenerated = '';
  PERFORM pg_temp.asadmin(ap, true);
  EXECUTE 'INSERT INTO public.complaint_rfis (' || cols || ') SELECT ' || cols || ' FROM jsonb_populate_record(NULL::public.complaint_rfis, $1)'
    USING (SELECT to_jsonb(x) FROM public.complaint_rfis x ORDER BY x.created_at DESC LIMIT 1)
          || jsonb_build_object('id', rfi, 'complaint_id', cmp, 'licensee_id', e, 'status', 'open', 'dispatched_at', now(), 'closed_at', NULL, 'closed_by', NULL, 'submitted_at', NULL, 'submitted_by', NULL, 'respondent_id', NULL, 'plan_id', NULL);
  PERFORM pg_temp.asadmin(ap, false);
  res := res || ' / link+open-request=' || pg_temp.ev(s, cmp);
  UPDATE public.entity_user_access SET is_active = false, end_date = now() - interval '1 day' WHERE id = lk;
  res := res || ' / ended-link+open-request=' || pg_temp.ev(s, cmp);
  UPDATE public.entity_user_access SET is_active = true, end_date = NULL, entity_id = e2 WHERE id = lk;
  res := res || ' / other-institution-link+open-request=' || pg_temp.ev(s, cmp);
  UPDATE public.entity_user_access SET entity_id = e WHERE id = lk;
  PERFORM pg_temp.asadmin(ap, true);
  UPDATE public.complaint_rfis SET status = 'closed', closed_at = now() WHERE id = rfi;
  PERFORM pg_temp.asadmin(ap, false);
  res := res || ' / link+closed-request=' || pg_temp.ev(s, cmp);
  -- staff
  res := res || ' || 3 officer(edit) no-regulator=' || pg_temp.ev(o, cmp);
  UPDATE public.profiles SET regulator_id = r2 WHERE id = o;
  res := res || ' / officer cross-regulator=' || pg_temp.ev(o, cmp);
  UPDATE public.profiles SET regulator_id = r1 WHERE id = o;
  res := res || ' / officer scoped=' || pg_temp.ev(o, cmp);
  UPDATE public.profiles SET regulator_id = NULL WHERE id = o;
  UPDATE public.profiles SET regulator_id = r1 WHERE id = nx;
  res := res || ' / clerk(no complaint permission) scoped=' || pg_temp.ev(nx, cmp);
  UPDATE public.complaints SET investigator_id = nx WHERE id = cmp;
  res := res || ' / clerk scoped+assigned-investigator=' || pg_temp.ev(nx, cmp);
  UPDATE public.profiles SET regulator_id = NULL WHERE id = nx;
  UPDATE public.complaints SET investigator_id = an WHERE id = cmp;
  res := res || ' / analyst assigned no-regulator=' || pg_temp.ev(an, cmp);
  UPDATE public.profiles SET regulator_id = r2 WHERE id = an;
  res := res || ' / analyst assigned cross-regulator=' || pg_temp.ev(an, cmp);
  UPDATE public.profiles SET regulator_id = r1 WHERE id = an;
  res := res || ' / analyst assigned scoped=' || pg_temp.ev(an, cmp);
  UPDATE public.profiles SET regulator_id = NULL WHERE id = an;
  res := res || ' || 4 approver(legacy admin) no-regulator=' || pg_temp.ev(ap, cmp);
  UPDATE public.profiles SET regulator_id = r2 WHERE id = ap;
  res := res || ' / approver(legacy admin) cross-regulator=' || pg_temp.ev(ap, cmp);
  UPDATE public.profiles SET regulator_id = NULL WHERE id = ap;
  res := res || ' || 5 no-regulator complaint: capturing officer=' || pg_temp.ev(o, cmp0) || ' / other staff=' || pg_temp.ev(an, cmp0) || ' / approver=' || pg_temp.ev(ap, cmp0);
  INSERT INTO public.user_roles (user_id, role) VALUES (ap, 'super_admin');
  res := res || ' || 6 synthetic-superadmin=' || pg_temp.ev(ap, cmp) || ' / ' || pg_temp.ev(ap, cmp0);
  RAISE EXCEPTION 'ROLLED BACK. %', res;
END $harness$;
