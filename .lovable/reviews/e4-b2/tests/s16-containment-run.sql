-- S16 containment: cancelled test (compact form actually run: builds the same routine bodies from the live
-- text; the body fingerprints printed must equal those of sql/v7/s16-containment-primary-user-replacement.sql).
-- Applies the containment, exercises both routes with existing synthetic
-- QA accounts and one QA institution, runs the rollback, then cancels everything. Nothing is kept.
DO $harness$
DECLARE res text := '';
 e uuid := 'c25f633d-2b01-4e80-9b7d-0aa5a48c6402';
 o uuid := '2a300cbb-81a2-4d18-8409-6840dc462876'; a uuid := '117aeb12-1313-46e1-a809-6e6e89c8f165';
 p1 uuid := '63f05552-b081-41a8-bac5-0dc3666e4fc9'; p2 uuid := 'df197149-b864-42dc-8f3c-7e862baae263';
 regs uuid[]; perm uuid; mem uuid; prim uuid; fil uuid;
 r1 uuid := gen_random_uuid(); r2 uuid := gen_random_uuid(); r3 uuid := gen_random_uuid(); r4 uuid := gen_random_uuid();
 snap text; snap2 text; l_rep text; l_asg text; l_dec text; k1 text; k2 text; k3 text;
BEGIN
  SET LOCAL lock_timeout = '3s';
  l_rep := pg_get_functiondef('public.entity_primary_user_replace_internal(uuid,uuid,uuid,text)'::regprocedure);
  l_asg := pg_get_functiondef('public.assign_primary_user(uuid,uuid)'::regprocedure);
  l_dec := pg_get_functiondef('public.entity_access_request_decide(uuid,boolean,text)'::regprocedure);
  k1 := $k$  PERFORM 1 FROM public.profiles WHERE id = _new_user OR id = ANY (v_outgoing) ORDER BY id FOR UPDATE;
$k$;
  k2 := $k$  v_res := public.entity_primary_user_replace_internal(_entity_id, _user_id, v_uid, 'direct');
$k$;
  k3 := $k$
  IF NOT _approve THEN
$k$;
  IF position(k1 in l_rep) = 0 OR position(k2 in l_asg) = 0 OR position(k3 in l_dec) = 0 THEN RAISE EXCEPTION 'ANCHOR MISSING'; END IF;
  EXECUTE replace(l_rep, k1, $g$  -- S16 containment: replacing an existing Primary User is suspended for every caller, Super
  -- Administrators included, until S16 (institution access integrity) is applied and verified.
  -- First-time assignment (no outgoing Primary User) is not affected. Nothing has been changed yet.
  IF cardinality(v_outgoing) > 0 THEN
    RAISE EXCEPTION 'PRIMARY_USER_REPLACEMENT_SUSPENDED_PENDING_S16' USING ERRCODE = 'PU516';
  END IF;

$g$ || k1);
  EXECUTE replace(l_asg, k2, $g$  BEGIN
    v_res := public.entity_primary_user_replace_internal(_entity_id, _user_id, v_uid, 'direct');
  EXCEPTION WHEN SQLSTATE 'PU516' THEN
    RETURN jsonb_build_object('error','Changing an existing Primary User is temporarily suspended. No change was made.',
      'code','S16_NOT_READY','http',409);
  END;
$g$);
  EXECUTE replace(l_dec, k3, $g$
  -- S16 containment: approving a change of an existing Primary User is suspended for every caller,
  -- Super Administrators included (also when the incoming person has no account yet). Rejection and
  -- every other request type are unaffected. Nothing has been changed at this point.
  IF _approve AND r.request_type = 'PRIMARY_USER_CHANGE' AND EXISTS (
       SELECT 1 FROM (
         SELECT a.user_id FROM public.entity_user_access a
          WHERE a.entity_id = r.entity_id AND a.access_type = 'primary_user' AND a.is_active
         UNION
         SELECT m.user_id FROM public.entity_user_memberships m
           JOIN public.entity_membership_roles mr ON mr.id = m.membership_role_id
          WHERE m.entity_id = r.entity_id AND mr.key = 'PRIMARY_REPRESENTATIVE' AND m.status = 'APPROVED'
       ) x LEFT JOIN public.profiles p ON p.id = x.user_id
       WHERE lower(p.email) IS DISTINCT FROM r.subject_email) THEN
    RAISE EXCEPTION 'PRIMARY_USER_REPLACEMENT_SUSPENDED_PENDING_S16' USING ERRCODE = 'PU516';
  END IF;
$g$ || k3);
  res := res || 'applied bodies: replace=' || (SELECT md5(prosrc) FROM pg_proc WHERE oid = 'public.entity_primary_user_replace_internal(uuid,uuid,uuid,text)'::regprocedure)
      || ' assign=' || (SELECT md5(prosrc) FROM pg_proc WHERE oid = 'public.assign_primary_user(uuid,uuid)'::regprocedure)
      || ' decide=' || (SELECT md5(prosrc) FROM pg_proc WHERE oid = 'public.entity_access_request_decide(uuid,boolean,text)'::regprocedure) || ' | ';

  CREATE FUNCTION pg_temp.run(actor uuid, q text) RETURNS text LANGUAGE plpgsql AS $r$
  DECLARE r text;
  BEGIN
    PERFORM set_config('request.jwt.claims', json_build_object('sub', actor, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', actor::text, true);
    BEGIN EXECUTE 'SELECT (' || q || ')::text' INTO r; EXCEPTION WHEN OTHERS THEN r := 'ERR ' || left(SQLERRM, 60); END;
    PERFORM set_config('request.jwt.claims', '', true); PERFORM set_config('request.jwt.claim.sub', '', true);
    RETURN CASE WHEN r LIKE '{%' THEN COALESCE(r::jsonb->>'code', 'OK ' || COALESCE(r::jsonb->>'previous_outcomes', '')) ELSE r END;
  END $r$;
  CREATE FUNCTION pg_temp.st(u uuid) RETURNS text LANGUAGE sql AS $s$
    SELECT '[' || COALESCE(p.role, '') || '/' || COALESCE(p.user_type::text, '') || '/inst=' || (p.licensee_id IS NOT NULL)::text
      || ' roles=' || COALESCE((SELECT string_agg(role::text, ',' ORDER BY role::text) FROM public.user_roles WHERE user_id = u), '')
      || ' portal=' || COALESCE((SELECT string_agg(r.name, ',' ORDER BY r.name) FROM public.user_dynamic_roles d JOIN public.roles r ON r.id = d.role_id WHERE d.user_id = u), '')
      || ' links=' || COALESCE((SELECT string_agg(access_type::text, ',') FROM public.entity_user_access WHERE user_id = u AND is_active), '')
      || ' endedlinks=' || (SELECT count(*) FROM public.entity_user_access WHERE user_id = u AND NOT is_active)
      || ' members=' || COALESCE((SELECT string_agg(mr.key, ',' ORDER BY mr.key) FROM public.entity_user_memberships m JOIN public.entity_membership_roles mr ON mr.id = m.membership_role_id WHERE m.user_id = u AND m.status = 'APPROVED'), '')
      || ' revoked=' || COALESCE((SELECT string_agg(mr.key, ',' ORDER BY mr.key) FROM public.entity_user_memberships m JOIN public.entity_membership_roles mr ON mr.id = m.membership_role_id WHERE m.user_id = u AND m.status = 'REVOKED'), '') || ']'
    FROM public.profiles p WHERE p.id = u $s$;


  CREATE FUNCTION pg_temp.snap(e uuid) RETURNS text LANGUAGE sql AS $s$
    SELECT 'links=' || (SELECT count(*) FROM public.entity_user_access WHERE entity_id = e AND access_type = 'primary_user' AND is_active)
      || ' ended=' || (SELECT count(*) FROM public.entity_user_access WHERE entity_id = e AND NOT is_active)
      || ' prim_members=' || (SELECT count(*) FROM public.entity_user_memberships m JOIN public.entity_membership_roles mr ON mr.id = m.membership_role_id WHERE m.entity_id = e AND m.status = 'APPROVED' AND mr.key = 'PRIMARY_REPRESENTATIVE')
      || ' revoked=' || (SELECT count(*) FROM public.entity_user_memberships WHERE entity_id = e AND status = 'REVOKED')
      || ' audit=' || (SELECT count(*) FROM public.audit_logs WHERE action = 'entity_primary_user_assigned' AND created_at >= now() - interval '1 minute') $s$;
  regs := public.sec_entity_regulators(e);
  SELECT id INTO prim FROM public.entity_membership_roles WHERE key = 'PRIMARY_REPRESENTATIVE';
  SELECT id INTO fil FROM public.entity_membership_roles WHERE key = 'FILING_USER';
  SELECT p.id INTO perm FROM public.sec_permissions p JOIN public.sec_modules m ON m.id = p.module_id WHERE m.key = 'license_management' AND p.key = 'assign_primary_user';
  res := res || 'roles_holding_permission_live=' || (SELECT count(*) FROM public.sec_role_permissions WHERE permission_id = perm)
      || ' internal_callable_by_user=' || has_function_privilege('authenticated', 'public.entity_primary_user_replace_internal(uuid,uuid,uuid,text)', 'EXECUTE')::text
      || ' internal_callable_by_anon=' || has_function_privilege('anon', 'public.entity_primary_user_replace_internal(uuid,uuid,uuid,text)', 'EXECUTE')::text;
  res := res || ' | C1 officer without permission=' || pg_temp.run(o, format('public.assign_primary_user(%L,%L)', e, p1));
  INSERT INTO public.sec_role_permissions (role_id, permission_id)
    SELECT ur.role_id, perm FROM public.sec_user_roles ur WHERE ur.user_id = o AND ur.status = 'active' LIMIT 1;
  UPDATE public.profiles SET regulator_id = regs[1] WHERE id IN (o, a);
  res := res || ' | C2 first-time assignment (no existing Primary)=' || pg_temp.run(o, format('public.assign_primary_user(%L,%L)', e, p1)) || ' ' || pg_temp.snap(e);
  snap := pg_temp.snap(e) || pg_temp.st(p1) || pg_temp.st(p2);
  res := res || ' | C3 officer with permission replaces p1 by p2=' || pg_temp.run(o, format('public.assign_primary_user(%L,%L)', e, p2));
  res := res || ' | C4 same user again=' || pg_temp.run(o, format('public.assign_primary_user(%L,%L)', e, p1));
  res := res || ' | C5 officer assigns self=' || pg_temp.run(o, format('public.assign_primary_user(%L,%L)', e, o));
  res := res || ' | C6 staff account as target=' || pg_temp.run(o, format('public.assign_primary_user(%L,%L)', e, a));
  res := res || ' | C7 backend calls shared routine directly=' || pg_temp.run(NULL, format('public.entity_primary_user_replace_internal(%L,%L,%L,''test'')', e, p2, a));
  SELECT m.id INTO mem FROM public.entity_user_memberships m WHERE m.user_id = p1 AND m.entity_id = e AND m.status = 'APPROVED' AND m.membership_role_id = prim;
  BEGIN
    INSERT INTO public.entity_user_access_requests (id, entity_id, request_type, requested_role_id, subject_email, subject_full_name, submitted_by, reviewed_by, reviewed_at, status, letter_path, reason, target_membership_id)
    SELECT r1, e, 'PRIMARY_USER_CHANGE', prim, lower(email), full_name, p1, o, now(), 'UNDER_REVIEW', 'qa/containment-test.pdf', 'Cancelled test', mem FROM public.profiles WHERE id = p2;
    INSERT INTO public.entity_user_access_requests (id, entity_id, request_type, requested_role_id, subject_email, subject_full_name, submitted_by, reviewed_by, reviewed_at, status, letter_path, reason, target_membership_id)
    VALUES (r2, e, 'PRIMARY_USER_CHANGE', prim, 'no-account-containment@qa.olras.invalid', 'Incoming Without Account', p1, o, now(), 'UNDER_REVIEW', 'qa/containment-test.pdf', 'Cancelled test', mem);
    INSERT INTO public.entity_user_access_requests (id, entity_id, request_type, requested_role_id, subject_email, subject_full_name, submitted_by, reviewed_by, reviewed_at, status, letter_path, reason)
    SELECT r3, e, 'ADD_USER', fil, lower(email), full_name, p1, o, now(), 'UNDER_REVIEW', 'qa/containment-test.pdf', 'Cancelled test' FROM public.profiles WHERE id = p2;
    INSERT INTO public.entity_user_access_requests (id, entity_id, request_type, requested_role_id, subject_email, subject_full_name, submitted_by, reviewed_by, reviewed_at, status, letter_path, reason, target_membership_id)
    SELECT r4, e, 'PRIMARY_USER_CHANGE', prim, lower(email), full_name, p1, o, now(), 'UNDER_REVIEW', 'qa/containment-test.pdf', 'Cancelled test', mem FROM public.profiles WHERE id = p2;
  EXCEPTION WHEN OTHERS THEN res := res || ' FIXTURE_ERR:' || left(SQLERRM, 120); END;
  res := res || ' | C8 reviewer tries to decide (maker-checker)=' || pg_temp.run(o, format('public.entity_access_request_decide(%L, true, ''Cancelled test'')', r1));
  res := res || ' | C9 separate approver approves Primary change=' || pg_temp.run(a, format('public.entity_access_request_decide(%L, true, ''Cancelled test'')', r1))
      || ' status=' || (SELECT status FROM public.entity_user_access_requests WHERE id = r1);
  res := res || ' | C10 approver approves Primary change, incoming has no account=' || pg_temp.run(a, format('public.entity_access_request_decide(%L, true, ''Cancelled test'')', r2))
      || ' status=' || (SELECT status FROM public.entity_user_access_requests WHERE id = r2);
  BEGIN
    INSERT INTO public.user_roles (user_id, role) VALUES (a, 'super_admin');
    res := res || ' | synthetic super admin=' || public.is_super_admin(a)::text;
  EXCEPTION WHEN OTHERS THEN res := res || ' | SUPER_FIXTURE_ERR:' || left(SQLERRM, 100); END;
  res := res || ' | C11 Super Administrator direct replacement=' || pg_temp.run(a, format('public.assign_primary_user(%L,%L)', e, p2));
  res := res || ' | C12 Super Administrator approves Primary change=' || pg_temp.run(a, format('public.entity_access_request_decide(%L, true, ''Cancelled test'')', r1))
      || ' status=' || (SELECT status FROM public.entity_user_access_requests WHERE id = r1);
  snap2 := pg_temp.snap(e) || pg_temp.st(p1) || pg_temp.st(p2);
  res := res || ' | NO SIDE EFFECTS after C3-C12=' || (snap = snap2)::text || ' events_on_blocked_requests=' || (SELECT count(*) FROM public.entity_user_access_request_events WHERE request_id IN (r1, r2));
  IF snap <> snap2 THEN res := res || ' BEFORE{' || snap || '} AFTER{' || snap2 || '}'; END IF;
  res := res || ' | C13 unrelated request (add user) approved=' || pg_temp.run(a, format('public.entity_access_request_decide(%L, true, ''Cancelled test'')', r3)) || ' p2' || pg_temp.st(p2);
  res := res || ' | C14 Primary change rejected (still allowed)=' || pg_temp.run(a, format('public.entity_access_request_decide(%L, false, ''Cancelled test'')', r4)) || ' ' || pg_temp.snap(e);
  -- rollback of the containment, then the same replacement goes through again (proves the rollback text)
  EXECUTE l_rep; EXECUTE l_asg; EXECUTE l_dec;

  res := res || ' | ROLLBACK fingerprints: replace=' || (SELECT md5(prosrc) = '980bbbd1064e0a97ca54b1bf274d5b10' FROM pg_proc WHERE oid = 'public.entity_primary_user_replace_internal(uuid,uuid,uuid,text)'::regprocedure)::text
      || ' assign=' || (SELECT md5(prosrc) = 'd345fa4b5dc6964ae523df616adedcd8' FROM pg_proc WHERE oid = 'public.assign_primary_user(uuid,uuid)'::regprocedure)::text
      || ' decide=' || (SELECT md5(prosrc) = '5fc67a421d929ea71537243869abcf01' FROM pg_proc WHERE oid = 'public.entity_access_request_decide(uuid,boolean,text)'::regprocedure)::text
      || ' internal_callable_by_user=' || has_function_privilege('authenticated', 'public.entity_primary_user_replace_internal(uuid,uuid,uuid,text)', 'EXECUTE')::text;
  RAISE EXCEPTION 'ROLLED BACK. %', res;
END $harness$;
