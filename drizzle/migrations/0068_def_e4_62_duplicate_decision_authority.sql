-- DEF-E4-62: one authority rule for every duplicate decision.
CREATE OR REPLACE FUNCTION public.complaint_duplicate_decision_allowed(_actor uuid, _pair_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $fn$
  SELECT _actor IS NOT NULL
     AND _pair_id IS NOT NULL
     AND public.has_complaint_perm(_actor, 'triage')
     AND EXISTS (SELECT 1 FROM public.complaint_duplicate_pairs dp WHERE dp.id = _pair_id)
     AND NOT EXISTS (
       SELECT 1
         FROM public.complaint_duplicate_pairs dp
         JOIN public.complaints c ON c.id IN (dp.primary_complaint_id, dp.candidate_complaint_id)
        WHERE dp.id = _pair_id
          AND NOT (
            public.is_super_admin(_actor)
            OR CASE
                 WHEN COALESCE(c.license_holder_id, c.licensee_id) IS NOT NULL
                   THEN public.sec_actor_covers_entity(_actor, COALESCE(c.license_holder_id, c.licensee_id))
                 WHEN c.regulator_id IS NOT NULL
                   THEN c.regulator_id = ANY (public.sec_user_regulators(_actor))
                 ELSE true
               END));
$fn$;
REVOKE EXECUTE ON FUNCTION public.complaint_duplicate_decision_allowed(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.complaint_duplicate_decision_allowed(uuid, uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.confirm_complaint_duplicate(_pair_id uuid, _parent_id uuid, _notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_pair record;
  v_child_regulator uuid;
  v_parent_regulator uuid;
BEGIN
  IF NOT public.complaint_duplicate_decision_allowed(auth.uid(), _pair_id) THEN
    RAISE EXCEPTION 'permission_denied' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_pair FROM public.complaint_duplicate_pairs WHERE id = _pair_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'pair_not_found' USING ERRCODE = 'P0002';
  END IF;

  IF _parent_id NOT IN (v_pair.primary_complaint_id, v_pair.candidate_complaint_id) THEN
    RAISE EXCEPTION 'parent_must_be_in_pair' USING ERRCODE = '22023';
  END IF;

  SELECT regulator_id INTO v_child_regulator FROM public.complaints
    WHERE id = CASE WHEN _parent_id = v_pair.primary_complaint_id THEN v_pair.candidate_complaint_id ELSE v_pair.primary_complaint_id END;
  SELECT regulator_id INTO v_parent_regulator FROM public.complaints WHERE id = _parent_id;

  IF v_child_regulator IS DISTINCT FROM v_parent_regulator THEN
    RAISE EXCEPTION 'regulator_mismatch' USING ERRCODE = '42501';
  END IF;

  UPDATE public.complaints
     SET parent_complaint_id = _parent_id,
         status = 'duplicate',
         updated_at = now()
   WHERE id = CASE WHEN _parent_id = v_pair.primary_complaint_id THEN v_pair.candidate_complaint_id ELSE v_pair.primary_complaint_id END;

  UPDATE public.complaint_duplicate_pairs
     SET status = 'confirmed',
         decided_at = now(),
         decided_by = auth.uid(),
         updated_at = now()
   WHERE id = _pair_id;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value, metadata)
  VALUES (auth.uid(), 'confirm_duplicate', 'complaint_duplicate_pairs', _pair_id::text,
          jsonb_build_object('status', 'confirmed'),
          jsonb_build_object('parent_complaint_id', _parent_id, 'notes', _notes));

  RETURN jsonb_build_object('pair_id', _pair_id, 'parent_complaint_id', _parent_id, 'status', 'confirmed');
END;
$function$;

CREATE OR REPLACE FUNCTION public.dismiss_complaint_duplicate(_pair_id uuid, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF NOT public.complaint_duplicate_decision_allowed(auth.uid(), _pair_id) THEN
    RAISE EXCEPTION 'permission_denied' USING ERRCODE = '42501';
  END IF;

  UPDATE public.complaint_duplicate_pairs
     SET status = 'dismissed',
         decided_at = now(),
         decided_by = auth.uid(),
         updated_at = now()
   WHERE id = _pair_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'pair_not_found' USING ERRCODE = 'P0002';
  END IF;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value, metadata)
  VALUES (auth.uid(), 'dismiss_duplicate', 'complaint_duplicate_pairs', _pair_id::text,
          jsonb_build_object('status', 'dismissed'),
          jsonb_build_object('reason', _reason));

  RETURN jsonb_build_object('pair_id', _pair_id, 'status', 'dismissed');
END;
$function$;

CREATE OR REPLACE FUNCTION public.decide_duplicate_pair(_id uuid, _action text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501'; END IF;
  IF NOT public.complaint_duplicate_decision_allowed(v_uid, _id) THEN RAISE EXCEPTION 'Not permitted' USING ERRCODE = '42501'; END IF;
  IF _action NOT IN ('linked','merged','dismissed','confirmed') THEN
    RAISE EXCEPTION 'Invalid action %', _action USING ERRCODE = '22023';
  END IF;
  UPDATE public.complaint_duplicate_pairs
     SET status=_action, decided_at=now(), decided_by=v_uid, updated_at=now()
   WHERE id = _id;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, metadata)
  VALUES (v_uid,'complaint.duplicate_decision','complaint_duplicate_pair',_id, jsonb_build_object('action',_action));
END; $function$;

-- Direct writes from a signed-in session are removed: decisions go through the routines above,
-- candidate rows are created by generate_complaint_duplicate_candidates (owner rights).
DROP POLICY IF EXISTS dup_pairs_write ON public.complaint_duplicate_pairs;
REVOKE INSERT, UPDATE, DELETE ON public.complaint_duplicate_pairs FROM authenticated, anon;

-- Self-test (rolled back).
DO $test$
DECLARE
  r text := '';
  v_sa uuid; v_probe uuid; v_viewer uuid; v_pair uuid; v_before text; v_ok boolean;
BEGIN
  BEGIN
    SELECT p.id INTO v_sa FROM public.profiles p WHERE public.is_super_admin(p.id) LIMIT 1;
    SELECT id INTO v_probe FROM public.profiles WHERE email = 'qa-s12-probe-1@qa.olras.invalid';
    SELECT id, status INTO v_pair, v_before FROM public.complaint_duplicate_pairs ORDER BY created_at LIMIT 1;
    SELECT p.id INTO v_viewer FROM public.profiles p
     WHERE public.has_complaint_perm(p.id, 'view_all') AND NOT public.has_complaint_perm(p.id, 'triage') LIMIT 1;
    IF v_sa IS NULL OR v_probe IS NULL OR v_pair IS NULL THEN r := r || 'FAIL:fixtures '; END IF;

    r := r || CASE WHEN NOT public.complaint_duplicate_decision_allowed(NULL, v_pair) THEN 'T1:ok ' ELSE 'FAIL:T1 ' END;
    r := r || CASE WHEN NOT public.complaint_duplicate_decision_allowed(v_probe, v_pair) THEN 'T2:ok ' ELSE 'FAIL:T2 ' END;
    r := r || CASE WHEN public.complaint_duplicate_decision_allowed(v_sa, v_pair) THEN 'T3:ok ' ELSE 'FAIL:T3 ' END;
    r := r || CASE WHEN NOT public.complaint_duplicate_decision_allowed(v_sa, gen_random_uuid()) THEN 'T4:ok ' ELSE 'FAIL:T4 ' END;
    IF v_viewer IS NULL THEN
      r := r || 'T5:no-view-only-account ';
    ELSE
      r := r || CASE WHEN NOT public.complaint_duplicate_decision_allowed(v_viewer, v_pair) THEN 'T5:ok ' ELSE 'FAIL:T5 ' END;
    END IF;

    -- T6 the routines refuse a caller without authority
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', COALESCE(v_viewer, v_probe), 'role', 'authenticated')::text, true);
    v_ok := false;
    BEGIN PERFORM public.dismiss_complaint_duplicate(v_pair, 'self-test');
    EXCEPTION WHEN insufficient_privilege THEN v_ok := true; END;
    r := r || CASE WHEN v_ok THEN 'T6a:ok ' ELSE 'FAIL:T6a ' END;
    v_ok := false;
    BEGIN PERFORM public.decide_duplicate_pair(v_pair, 'confirmed');
    EXCEPTION WHEN insufficient_privilege THEN v_ok := true; END;
    r := r || CASE WHEN v_ok THEN 'T6b:ok ' ELSE 'FAIL:T6b ' END;
    v_ok := false;
    BEGIN PERFORM public.confirm_complaint_duplicate(v_pair, gen_random_uuid(), NULL);
    EXCEPTION WHEN insufficient_privilege THEN v_ok := true; END;
    r := r || CASE WHEN v_ok THEN 'T6c:ok ' ELSE 'FAIL:T6c ' END;
    r := r || CASE WHEN (SELECT status FROM public.complaint_duplicate_pairs WHERE id = v_pair) = v_before THEN 'T6d:ok ' ELSE 'FAIL:T6d ' END;

    -- T7 an authorised caller still passes the authority check (stops at input validation)
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_sa, 'role', 'authenticated')::text, true);
    v_ok := false;
    BEGIN PERFORM public.decide_duplicate_pair(v_pair, 'not-an-action');
    EXCEPTION WHEN invalid_parameter_value THEN v_ok := true; WHEN OTHERS THEN v_ok := false; END;
    r := r || CASE WHEN v_ok THEN 'T7:ok ' ELSE 'FAIL:T7 ' END;

    -- T8 no direct write rule or privilege remains for signed-in sessions
    r := r || CASE WHEN NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='complaint_duplicate_pairs' AND cmd <> 'SELECT')
                    AND NOT has_table_privilege('authenticated', 'public.complaint_duplicate_pairs', 'INSERT, UPDATE, DELETE')
                   THEN 'T8:ok ' ELSE 'FAIL:T8 ' END;

    RAISE EXCEPTION 'SELFTEST_ROLLBACK:%', r;
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM NOT LIKE 'SELFTEST_ROLLBACK:%' THEN RAISE; END IF;
    r := SQLERRM;
  END;
  IF r LIKE '%FAIL%' THEN
    RAISE EXCEPTION 'DEF-E4-62 self-test failed: %', r;
  END IF;
END
$test$;