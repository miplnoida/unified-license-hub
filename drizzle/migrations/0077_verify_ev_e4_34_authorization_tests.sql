-- EV-E4-34: authorization tests only. Everything inside the inner block is rolled back.
DO $verify$
DECLARE
  v_sa uuid; v_view uuid; v_se uuid; v_rand uuid := gen_random_uuid();
  v_m uuid := 'f7f97c1d-e172-461c-87e0-b6d5ebb61195';          -- institution user (secondary), holds preparer memberships
  v_m_entity uuid := '69d93314-569b-490d-acdf-3e313cd428ba';
  v_ppoc_role uuid := '91a94300-e518-4ec3-8d30-192e9ce45671';   -- holds entity_membership.manage
  v_perm_propose uuid := 'e9ff43f4-400b-48ca-88f2-9a0202eaea38';
  v_perm_view uuid := 'e024eb66-0279-4ed7-b20c-43849fd0f4e9';
  v_addr uuid := '293b0e17-548e-4324-a378-75649a8464fe';
  v_pair uuid := '8b865e10-0bbd-4d54-b7f5-365561cad6c2';
  v_pair_primary uuid := '6b23486f-08fa-4b6c-b551-a4e50c36ef00';
  v_pair_candidate uuid := '6bbfef5a-2022-4c6d-892f-85e305eb7aa6';
  v_other_row uuid; v_own_row uuid; v_j jsonb; v_cnt int; v_hit boolean; v_ret uuid; v_cfg uuid; v_status text;
BEGIN
  SELECT p.id INTO v_sa FROM public.profiles p WHERE public.is_super_admin(p.id) ORDER BY p.id LIMIT 1;
  SELECT p.id INTO v_view FROM public.profiles p
   WHERE public.sec_has_permission(p.id, 'complaint_management', 'view')
     AND NOT public.has_complaint_perm(p.id, 'triage') AND NOT public.has_complaint_perm(p.id, 'escalate')
   ORDER BY p.id LIMIT 1;
  SELECT p.id INTO v_se FROM public.profiles p
   WHERE public.sec_has_permission(p.id, 'settings', 'edit') AND NOT public.is_super_admin(p.id)
   ORDER BY p.id LIMIT 1;
  SELECT id INTO v_cfg FROM public.return_configs ORDER BY id LIMIT 1;
  SELECT id INTO v_own_row FROM public.entity_user_memberships WHERE user_id = v_m ORDER BY id LIMIT 1;
  SELECT id INTO v_other_row FROM public.entity_user_memberships WHERE user_id <> v_m ORDER BY id LIMIT 1;

  IF v_sa IS NULL OR v_view IS NULL THEN RAISE EXCEPTION 'VERIFY fixture missing: super administrator / view-only complaint user'; END IF;
  IF v_se IS NULL THEN RAISE EXCEPTION 'VERIFY fixture missing: settings editor who is not a super administrator'; END IF;
  IF v_cfg IS NULL OR v_own_row IS NULL OR v_other_row IS NULL THEN RAISE EXCEPTION 'VERIFY fixture missing: return configuration / membership rows'; END IF;
  IF public.is_super_admin(v_m) OR public.is_collab_admin(v_m) OR NOT public.has_external_role(v_m) THEN
    RAISE EXCEPTION 'VERIFY fixture missing: ordinary institution user'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.entity_user_access a WHERE a.user_id = v_m AND a.entity_id = v_m_entity
                  AND public.entity_link_current(a.is_active, a.start_date, a.end_date)) THEN
    RAISE EXCEPTION 'VERIFY fixture missing: current institution link'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.complaint_duplicate_pairs WHERE id = v_pair AND status = 'pending'
                  AND primary_complaint_id = v_pair_primary AND candidate_complaint_id = v_pair_candidate) THEN
    RAISE EXCEPTION 'VERIFY fixture missing: pending duplicate pair'; END IF;

  BEGIN
    -- Temporary test roles, granted by a super administrator (never self-granted).
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_sa, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_sa::text, true);
    INSERT INTO public.sec_user_roles (user_id, role_id, status, assigned_by)
    VALUES (v_m, v_ppoc_role, 'active', v_sa)
    ON CONFLICT (user_id, role_id) DO UPDATE SET status = 'active', effective_from = NULL, effective_until = NULL;
    INSERT INTO public.sec_role_permissions (role_id, permission_id, created_by)
    SELECT v_ppoc_role, x, v_sa FROM unnest(ARRAY[v_perm_propose, v_perm_view]) x
     WHERE NOT EXISTS (SELECT 1 FROM public.sec_role_permissions rp WHERE rp.role_id = v_ppoc_role AND rp.permission_id = x);
    IF NOT public.sec_has_permission(v_m, 'entity_membership', 'manage')
       OR NOT public.has_permission(v_m, 'entity_structure', 'propose') THEN
      RAISE EXCEPTION 'VERIFY: persona did not receive the test permissions'; END IF;

    -- ---------- P05: membership manager and their own row (write right lent to clients for the test only) ----------
    GRANT INSERT, UPDATE ON public.entity_user_memberships TO authenticated;
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_m, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_m::text, true);
    SELECT to_jsonb(t) || jsonb_build_object('id', gen_random_uuid(), 'status', 'REJECTED') INTO v_j
      FROM public.entity_user_memberships t WHERE t.id = v_own_row;
    SET LOCAL ROLE authenticated;
    UPDATE public.entity_user_memberships SET authority_evidence_reference = 'verify-ev-e4-34' WHERE id = v_own_row;
    GET DIAGNOSTICS v_cnt = ROW_COUNT;
    IF v_cnt <> 0 THEN RESET ROLE; RAISE EXCEPTION 'VERIFY P05: manager changed own membership'; END IF;
    v_hit := false;
    BEGIN
      INSERT INTO public.entity_user_memberships SELECT * FROM jsonb_populate_record(NULL::public.entity_user_memberships, v_j);
    EXCEPTION WHEN insufficient_privilege THEN v_hit := true; END;
    IF NOT v_hit THEN RESET ROLE; RAISE EXCEPTION 'VERIFY P05: manager created own membership'; END IF;
    UPDATE public.entity_user_memberships SET authority_evidence_reference = authority_evidence_reference WHERE id = v_other_row;
    GET DIAGNOSTICS v_cnt = ROW_COUNT;
    SELECT count(*) INTO v_status FROM public.entity_user_memberships WHERE id = v_own_row;
    RESET ROLE;
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'VERIFY P05: manager could not edit another person''s membership'; END IF;
    IF v_status <> '1' THEN RAISE EXCEPTION 'VERIFY P05: manager can no longer read own membership'; END IF;

    -- ---------- P08: creator of a return whose institution link has ended ----------
    INSERT INTO public.returns_filed (entity_id, return_configuration_id, return_year, return_period, period_start_date, period_end_date, created_by)
    VALUES (v_m_entity, v_cfg, 2099, 'VERIFY-EV-E4-34', DATE '2099-01-01', DATE '2099-03-31', v_m) RETURNING id INTO v_ret;
    IF NOT public.can_access_review_entity(v_m, 'return', v_ret) THEN
      RAISE EXCEPTION 'VERIFY P08: current institution user cannot read review comments'; END IF;
    UPDATE public.entity_user_access SET is_active = false WHERE user_id = v_m AND entity_id = v_m_entity;
    IF public.can_access_review_entity(v_m, 'return', v_ret) THEN
      RAISE EXCEPTION 'VERIFY P08: former institution user still reads review comments'; END IF;
    UPDATE public.returns_filed SET created_by = v_sa WHERE id = v_ret;
    IF NOT public.can_access_review_entity(v_sa, 'return', v_ret) THEN
      RAISE EXCEPTION 'VERIFY P08: staff creator lost access'; END IF;

    -- ---------- P09: proposer outside scope ----------
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_m, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_m::text, true);
    v_hit := false;
    BEGIN PERFORM public.address_usage_propose(v_addr, 'ENTITY', v_rand, 'REGISTERED', DATE '2099-01-01');
    EXCEPTION WHEN insufficient_privilege THEN v_hit := (SQLERRM LIKE 'ADDRESS_SUBJECT_OUT_OF_SCOPE%'); END;
    IF NOT v_hit THEN RAISE EXCEPTION 'VERIFY P09: out-of-scope proposal accepted'; END IF;
    IF EXISTS (SELECT 1 FROM public.address_usages WHERE subject_id = v_rand) THEN RAISE EXCEPTION 'VERIFY P09: out-of-scope link stored'; END IF;

    -- ---------- Screening provider "verified" flag ----------
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_se, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_se::text, true);
    SET LOCAL ROLE authenticated;
    v_hit := false;
    BEGIN UPDATE public.integration_connections SET provider_verified = true WHERE integration_key = 'sanctions_screening';
    EXCEPTION WHEN insufficient_privilege THEN v_hit := (SQLERRM = 'provider_verified_server_only'); END;
    RESET ROLE;
    IF NOT v_hit THEN RAISE EXCEPTION 'VERIFY: settings editor marked a provider verified'; END IF;
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_sa, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_sa::text, true);
    SET LOCAL ROLE authenticated;
    v_hit := false;
    BEGIN UPDATE public.integration_connections SET provider_verified = true WHERE integration_key = 'sanctions_screening';
    EXCEPTION WHEN insufficient_privilege THEN v_hit := (SQLERRM = 'provider_verified_server_only'); END;
    RESET ROLE;
    IF NOT v_hit THEN RAISE EXCEPTION 'VERIFY: super administrator marked a provider verified'; END IF;
    IF EXISTS (SELECT 1 FROM public.integration_connections WHERE integration_key = 'sanctions_screening' AND provider_verified) THEN
      RAISE EXCEPTION 'VERIFY: verified flag changed'; END IF;
    PERFORM set_config('request.jwt.claims', '', true);
    PERFORM set_config('request.jwt.claim.sub', '', true);
    UPDATE public.integration_connections SET provider_verified = true WHERE integration_key = 'sanctions_screening';
    GET DIAGNOSTICS v_cnt = ROW_COUNT;
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'VERIFY: trusted backend could not record verification'; END IF;

    -- ---------- Duplicate-complaint decision ----------
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_view, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_view::text, true);
    v_hit := false;
    BEGIN PERFORM public.confirm_complaint_duplicate(v_pair, v_pair_primary, 'verify');
    EXCEPTION WHEN insufficient_privilege THEN v_hit := true; END;
    IF NOT v_hit THEN RAISE EXCEPTION 'VERIFY: view-only account confirmed a duplicate'; END IF;
    v_hit := false;
    BEGIN PERFORM public.dismiss_complaint_duplicate(v_pair, 'verify');
    EXCEPTION WHEN insufficient_privilege THEN v_hit := true; END;
    IF NOT v_hit THEN RAISE EXCEPTION 'VERIFY: view-only account dismissed a duplicate'; END IF;
    SET LOCAL ROLE authenticated;
    v_cnt := 0;
    BEGIN
      UPDATE public.complaint_duplicate_pairs SET status = 'confirmed' WHERE id = v_pair;
      GET DIAGNOSTICS v_cnt = ROW_COUNT;
    EXCEPTION WHEN insufficient_privilege THEN v_cnt := 0; END;
    RESET ROLE;
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'VERIFY: view-only account wrote the pair directly'; END IF;
    SELECT status INTO v_status FROM public.complaint_duplicate_pairs WHERE id = v_pair;
    IF v_status <> 'pending' OR EXISTS (SELECT 1 FROM public.complaints WHERE id = v_pair_candidate AND status = 'duplicate' AND parent_complaint_id = v_pair_primary) THEN
      RAISE EXCEPTION 'VERIFY: refused decision changed records'; END IF;

    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_sa, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_sa::text, true);
    PERFORM public.confirm_complaint_duplicate(v_pair, v_pair_primary, 'verify');
    SELECT status INTO v_status FROM public.complaint_duplicate_pairs WHERE id = v_pair;
    IF v_status <> 'confirmed' THEN RAISE EXCEPTION 'VERIFY: authorised decision not recorded (%)', v_status; END IF;

    RAISE EXCEPTION 'VERIFY_ROLLBACK' USING ERRCODE = 'ZZ999';
  EXCEPTION WHEN SQLSTATE 'ZZ999' THEN
    NULL;
  END;

  RESET ROLE;
  PERFORM set_config('request.jwt.claims', '', true);
  PERFORM set_config('request.jwt.claim.sub', '', true);

  -- Nothing was kept.
  IF has_table_privilege('authenticated', 'public.entity_user_memberships', 'INSERT')
     OR EXISTS (SELECT 1 FROM public.returns_filed WHERE return_period = 'VERIFY-EV-E4-34')
     OR EXISTS (SELECT 1 FROM public.complaint_duplicate_pairs WHERE id = v_pair AND status <> 'pending') THEN
    RAISE EXCEPTION 'VERIFY: test state was not rolled back';
  END IF;
END $verify$;