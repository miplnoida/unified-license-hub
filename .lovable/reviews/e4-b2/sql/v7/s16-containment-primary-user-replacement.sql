-- S16 containment (NOT APPLIED - for owner approval).
-- Suspends replacement of an existing Primary User on both routes (direct assignment and approved
-- portal-access request) for every caller, Super Administrators included, until S16 is applied and
-- verified. Both routes use the shared routine, so one guard covers both. First-time assignment and all
-- other access-request operations are unchanged. No data is changed. Lifted only by running the rollback
-- (or a later approved change); there is no switch any account or backend function can flip.

CREATE OR REPLACE FUNCTION public.entity_primary_user_replace_internal(_entity_id uuid, _new_user uuid, _actor uuid, _source text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_now timestamptz := now();
  v_primary_role uuid;
  v_out uuid;
  v_outgoing uuid[];
  v_other_primary uuid;
  v_other_access uuid;
  v_outcome text;
  v_outcomes jsonb := '{}'::jsonb;
  v_mem uuid;
BEGIN
  IF _entity_id IS NULL OR _new_user IS NULL OR _actor IS NULL THEN
    RAISE EXCEPTION 'PRIMARY_USER_REPLACEMENT_INVALID' USING ERRCODE = '22023';
  END IF;
  IF _actor = _new_user THEN
    RAISE EXCEPTION 'PRIMARY_USER_SELF_ASSIGNMENT_REFUSED' USING ERRCODE = '42501';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.licensees WHERE id = _entity_id)
     OR NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = _new_user) THEN
    RAISE EXCEPTION 'PRIMARY_USER_REPLACEMENT_NOT_FOUND' USING ERRCODE = '22023';
  END IF;
  -- Staff and protected accounts are never given an institution.
  IF public.is_internal_staff(_new_user)
     OR EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _new_user AND p.user_type = 'employee')
     OR EXISTS (SELECT 1 FROM public.user_roles ur WHERE ur.user_id = _new_user
                 AND ur.role::text NOT IN ('applicant','pre_licensee','licensee_primary','licensee_secondary'))
     OR EXISTS (SELECT 1 FROM public.sec_user_roles ur WHERE ur.user_id = _new_user AND ur.status = 'active'
                 AND public.sec_role_is_protected(ur.role_id)) THEN
    RAISE EXCEPTION 'PRIMARY_USER_TARGET_NOT_ELIGIBLE' USING ERRCODE = '42501';
  END IF;

  SELECT id INTO v_primary_role FROM public.entity_membership_roles WHERE key = 'PRIMARY_REPRESENTATIVE';

  -- One replacement per institution at a time; accounts are then locked in a fixed order.
  PERFORM pg_advisory_xact_lock(hashtextextended('assign_primary_user:' || _entity_id::text, 0));
  PERFORM 1 FROM public.entity_user_access
    WHERE entity_id = _entity_id AND access_type = 'primary_user' AND is_active FOR UPDATE;

  SELECT COALESCE(array_agg(DISTINCT x.user_id), '{}'::uuid[]) INTO v_outgoing FROM (
    SELECT a.user_id FROM public.entity_user_access a
     WHERE a.entity_id = _entity_id AND a.access_type = 'primary_user' AND a.is_active
    UNION
    SELECT m.user_id FROM public.entity_user_memberships m
     WHERE m.entity_id = _entity_id AND m.membership_role_id = v_primary_role AND m.status = 'APPROVED'
  ) x WHERE x.user_id <> _new_user;

  -- S16 containment: replacing an existing Primary User is suspended for every caller, Super
  -- Administrators included, until S16 (institution access integrity) is applied and verified.
  -- First-time assignment (no outgoing Primary User) is not affected. Nothing has been changed yet.
  IF cardinality(v_outgoing) > 0 THEN
    RAISE EXCEPTION 'PRIMARY_USER_REPLACEMENT_SUSPENDED_PENDING_S16' USING ERRCODE = 'PU516';
  END IF;

  PERFORM 1 FROM public.profiles WHERE id = _new_user OR id = ANY (v_outgoing) ORDER BY id FOR UPDATE;

  PERFORM set_config('app.primary_user_replacement', 'on', true);

  FOREACH v_out IN ARRAY v_outgoing LOOP
    -- 1. End only this institution's Primary link and Primary membership.
    UPDATE public.entity_user_access SET is_active = false, end_date = v_now
     WHERE user_id = v_out AND entity_id = _entity_id AND access_type = 'primary_user' AND is_active;
    UPDATE public.entity_user_memberships
       SET status = 'REVOKED', revoked_at = v_now, revoked_by = _actor, effective_to = v_now,
           revocation_reason = 'Primary User replaced (' || COALESCE(_source, 'direct') || ')', updated_at = v_now
     WHERE user_id = v_out AND entity_id = _entity_id AND membership_role_id = v_primary_role AND status = 'APPROVED';

    -- 2. What the outgoing user still holds independently (current, in-date access only).
    SELECT x.entity_id INTO v_other_primary FROM (
      SELECT a.entity_id, a.start_date AS since FROM public.entity_user_access a
       WHERE a.user_id = v_out AND a.access_type = 'primary_user' AND a.is_active
         AND (a.start_date IS NULL OR a.start_date <= v_now) AND (a.end_date IS NULL OR a.end_date > v_now)
      UNION ALL
      SELECT m.entity_id, m.effective_from FROM public.entity_user_memberships m
       WHERE m.user_id = v_out AND m.membership_role_id = v_primary_role AND m.status = 'APPROVED'
         AND (m.effective_from IS NULL OR m.effective_from <= v_now) AND (m.effective_to IS NULL OR m.effective_to > v_now)
    ) x ORDER BY x.since NULLS LAST LIMIT 1;
    SELECT x.entity_id INTO v_other_access FROM (
      SELECT a.entity_id, a.start_date AS since FROM public.entity_user_access a
       WHERE a.user_id = v_out AND a.access_type <> 'primary_user' AND a.is_active
         AND (a.start_date IS NULL OR a.start_date <= v_now) AND (a.end_date IS NULL OR a.end_date > v_now)
      UNION ALL
      SELECT m.entity_id, m.effective_from FROM public.entity_user_memberships m
       WHERE m.user_id = v_out AND m.membership_role_id <> v_primary_role AND m.status = 'APPROVED'
         AND (m.effective_from IS NULL OR m.effective_from <= v_now) AND (m.effective_to IS NULL OR m.effective_to > v_now)
    ) x ORDER BY x.since NULLS LAST LIMIT 1;

    -- 3. Profile and role stores follow what is left. Account type only takes
    --    employee / primary / secondary; 'primary' is what every public applicant carries.
    IF v_other_primary IS NOT NULL THEN
      v_outcome := 'kept_primary_elsewhere';
      UPDATE public.profiles SET licensee_id = v_other_primary, updated_at = v_now
       WHERE id = v_out AND licensee_id = _entity_id;
    ELSIF v_other_access IS NOT NULL THEN
      v_outcome := 'kept_independent_access';
      UPDATE public.profiles
         SET role = 'licensee_secondary', user_type = 'secondary', licensee_id = v_other_access, updated_at = v_now
       WHERE id = v_out AND (licensee_id = _entity_id OR licensee_id IS NULL);
      UPDATE public.sec_user_roles ur SET status = 'inactive', effective_until = v_now
       WHERE ur.user_id = v_out AND ur.status = 'active'
         AND ur.role_id IN (SELECT id FROM public.sec_roles WHERE name = 'Licensee Primary User');
      INSERT INTO public.user_roles (user_id, role) VALUES (v_out, 'licensee_secondary'::app_role)
      ON CONFLICT (user_id, role) DO NOTHING;
      DELETE FROM public.user_roles WHERE user_id = v_out AND role = 'licensee_primary'::app_role;
    ELSE
      v_outcome := 'became_applicant';
      UPDATE public.profiles
         SET role = 'applicant', user_type = 'primary', licensee_id = NULL, updated_at = v_now
       WHERE id = v_out AND (licensee_id = _entity_id OR licensee_id IS NULL);
      UPDATE public.sec_user_roles ur SET status = 'inactive', effective_until = v_now
       WHERE ur.user_id = v_out AND ur.status = 'active'
         AND ur.role_id IN (SELECT id FROM public.sec_roles WHERE name IN ('Licensee Primary User', 'Licensee Secondary User'));
      DELETE FROM public.user_dynamic_roles d USING public.roles r
       WHERE d.role_id = r.id AND d.user_id = v_out AND r.name = 'Regulated Entity User';
      INSERT INTO public.user_roles (user_id, role) VALUES (v_out, 'applicant'::app_role)
      ON CONFLICT (user_id, role) DO NOTHING;
      DELETE FROM public.user_roles WHERE user_id = v_out
         AND role IN ('licensee_primary'::app_role, 'licensee_secondary'::app_role);
    END IF;
    v_outcomes := v_outcomes || jsonb_build_object(v_out::text, v_outcome);
  END LOOP;

  -- 4. Incoming user: one Primary link and one Primary membership for this institution.
  UPDATE public.entity_user_access SET is_active = false, end_date = v_now
   WHERE user_id = _new_user AND entity_id = _entity_id AND is_active AND access_type <> 'primary_user';
  IF NOT EXISTS (SELECT 1 FROM public.entity_user_access
                  WHERE user_id = _new_user AND entity_id = _entity_id AND access_type = 'primary_user' AND is_active) THEN
    INSERT INTO public.entity_user_access (user_id, entity_id, access_type, is_active, start_date, created_by)
    VALUES (_new_user, _entity_id, 'primary_user', true, v_now, _actor);
  END IF;

  SELECT id INTO v_mem FROM public.entity_user_memberships
   WHERE user_id = _new_user AND entity_id = _entity_id AND status = 'APPROVED'
   ORDER BY (membership_role_id = v_primary_role) DESC, approved_at DESC NULLS LAST LIMIT 1;
  IF v_mem IS NULL THEN
    INSERT INTO public.entity_user_memberships (user_id, entity_id, membership_role_id, status, effective_from,
                                                requested_by, approved_at, approved_by, authority_evidence_reference)
    VALUES (_new_user, _entity_id, v_primary_role, 'APPROVED', v_now, _actor, v_now, _actor, COALESCE(_source, 'direct'))
    RETURNING id INTO v_mem;
  ELSE
    UPDATE public.entity_user_memberships SET membership_role_id = v_primary_role, updated_at = v_now
     WHERE id = v_mem AND membership_role_id <> v_primary_role;
  END IF;

  UPDATE public.profiles
     SET role = 'licensee_primary', user_type = 'primary', licensee_id = _entity_id, updated_at = v_now
   WHERE id = _new_user;
  -- Same assignments a Primary User receives at licence approval (the insert seeds the portal role).
  INSERT INTO public.user_roles (user_id, role) VALUES (_new_user, 'licensee_primary'::app_role)
  ON CONFLICT (user_id, role) DO NOTHING;
  PERFORM public.seed_external_portal_defaults(_new_user, _entity_id, 'licensee_primary'::app_role, _actor);

  PERFORM set_config('app.primary_user_replacement', 'off', true);

  PERFORM public.create_audit_log(
    _actor, 'entity_primary_user_assigned', 'licensee', _entity_id::text, NULL,
    jsonb_build_object('new_primary_user_id', _new_user, 'previous_primary_user_ids', to_jsonb(v_outgoing),
                       'previous_primary_outcomes', v_outcomes, 'source', COALESCE(_source, 'direct'),
                       'membership_id', v_mem),
    NULL);

  RETURN jsonb_build_object('previous_user_ids', to_jsonb(v_outgoing), 'previous_outcomes', v_outcomes, 'membership_id', v_mem);
END;
$function$;

REVOKE ALL ON FUNCTION public.entity_primary_user_replace_internal(uuid, uuid, uuid, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.entity_primary_user_replace_internal(uuid, uuid, uuid, text) TO service_role;

CREATE OR REPLACE FUNCTION public.assign_primary_user(_entity_id uuid, _user_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_res jsonb;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('error','Not authenticated','code','UNAUTHORIZED','http',401);
  END IF;
  -- Dedicated permission (owner decision): Super Administrator, or internal staff holding
  -- "Assign Primary User". Built-in administrator level alone is no longer enough.
  IF NOT COALESCE(public.is_super_admin(v_uid)
       OR (public.is_internal_staff(v_uid)
           AND public.has_permission(v_uid, 'license_management', 'assign_primary_user')), false) THEN
    RETURN jsonb_build_object('error','You do not have permission to assign a Primary User','code','FORBIDDEN','http',403);
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.licensees WHERE id = _entity_id) THEN
    RETURN jsonb_build_object('error','Entity not found','code','ENTITY_NOT_FOUND','http',404);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = _user_id) THEN
    RETURN jsonb_build_object('error','User not found','code','USER_NOT_FOUND','http',404);
  END IF;

  -- Strict scope: every regulator of the institution must be inside the officer's own regulators;
  -- an institution with no resolvable regulator is Super-Administrator-only.
  IF NOT COALESCE(public.sec_actor_covers_entity(v_uid, _entity_id), false) THEN
    RETURN jsonb_build_object('error','This institution is outside your regulator scope','code','ENTITY_OUT_OF_SCOPE','http',403);
  END IF;
  -- Nobody assigns themselves, or acts on an institution they belong to.
  IF v_uid = _user_id
     OR EXISTS (SELECT 1 FROM public.entity_user_memberships m WHERE m.user_id = v_uid AND m.entity_id = _entity_id AND m.status = 'APPROVED')
     OR EXISTS (SELECT 1 FROM public.entity_user_access a WHERE a.user_id = v_uid AND a.entity_id = _entity_id AND a.is_active)
     OR EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = v_uid AND p.licensee_id = _entity_id) THEN
    RETURN jsonb_build_object('error','You cannot assign a Primary User for an institution you belong to','code','CONFLICT_OF_INTEREST','http',403);
  END IF;
  IF public.is_internal_staff(_user_id)
     OR EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _user_id
              AND (p.user_type = 'employee'
                   OR (p.licensee_id IS NOT NULL AND p.licensee_id <> _entity_id)))
     OR EXISTS (SELECT 1 FROM public.user_roles ur WHERE ur.user_id = _user_id
                 AND ur.role::text NOT IN ('applicant','pre_licensee','licensee_primary','licensee_secondary'))
     OR EXISTS (SELECT 1 FROM public.sec_user_roles ur WHERE ur.user_id = _user_id AND ur.status = 'active'
                 AND public.sec_role_is_protected(ur.role_id)) THEN
    RETURN jsonb_build_object('error','This account cannot be made a Primary User of this institution','code','TARGET_NOT_ELIGIBLE','http',409);
  END IF;
  IF EXISTS (SELECT 1 FROM public.entity_user_access
              WHERE entity_id = _entity_id AND access_type = 'primary_user' AND is_active AND user_id = _user_id) THEN
    RETURN jsonb_build_object('error','This user is already the active Primary User for this entity.',
      'code','ALREADY_PRIMARY','http',409);
  END IF;

  BEGIN
    v_res := public.entity_primary_user_replace_internal(_entity_id, _user_id, v_uid, 'direct');
  EXCEPTION WHEN SQLSTATE 'PU516' THEN
    RETURN jsonb_build_object('error','Changing an existing Primary User is temporarily suspended. No change was made.',
      'code','S16_NOT_READY','http',409);
  END;

  RETURN jsonb_build_object('success', true, 'http', 200,
    'entity_id', _entity_id, 'user_id', _user_id,
    'previous_user_id', v_res->'previous_user_ids'->>0,
    'previous_outcomes', v_res->'previous_outcomes');
END;
$function$;

CREATE OR REPLACE FUNCTION public.entity_access_request_decide(_id uuid, _approve boolean, _notes text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); r entity_user_access_requests%ROWTYPE; v_user uuid; v_mem uuid; v_status text;
  v_auth_rep uuid;
BEGIN
  PERFORM public.entity_access_request_authority(v_uid, _id, 'decide');
  IF coalesce(btrim(_notes),'')='' THEN RAISE EXCEPTION 'Decision notes are required'; END IF;
  SELECT * INTO r FROM entity_user_access_requests WHERE id=_id FOR UPDATE;
  IF r.id IS NULL OR r.status <> 'UNDER_REVIEW' THEN RAISE EXCEPTION 'Request must be reviewed before a decision'; END IF;
  -- Re-checked on the locked row, so nothing can change between the check and the decision.
  PERFORM public.entity_access_request_authority(v_uid, _id, 'decide');
  IF r.reviewed_by = v_uid THEN RAISE EXCEPTION 'The reviewing officer cannot also decide (maker-checker)' USING ERRCODE='42501'; END IF;
  IF r.submitted_by = v_uid THEN RAISE EXCEPTION 'The requester cannot decide' USING ERRCODE='42501'; END IF;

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

  IF NOT _approve THEN
    v_status := 'REJECTED';
  ELSIF r.request_type = 'CHANGE_ROLE' THEN
    UPDATE entity_user_memberships SET membership_role_id=r.requested_role_id, updated_at=now() WHERE id=r.target_membership_id;
    v_mem := r.target_membership_id; v_status := 'APPROVED';
  ELSIF r.request_type = 'REMOVE_USER' THEN
    UPDATE entity_user_memberships SET status='REVOKED', revoked_at=now(), revoked_by=v_uid, effective_to=now(),
      revocation_reason='Access request '||r.reference, updated_at=now() WHERE id=r.target_membership_id;
    v_mem := r.target_membership_id; v_status := 'APPROVED';
  ELSE
    SELECT id INTO v_user FROM profiles WHERE lower(email)=r.subject_email LIMIT 1;
    IF v_user IS NULL THEN
      v_status := 'APPROVED_PENDING_PROVISIONING';
    ELSE
      SELECT id INTO v_mem FROM entity_user_memberships WHERE user_id=v_user AND entity_id=r.entity_id AND status='APPROVED' LIMIT 1;
      IF v_mem IS NULL THEN
        INSERT INTO entity_user_memberships(user_id,entity_id,membership_role_id,status,effective_from,requested_by,approved_at,approved_by,authority_evidence_reference)
        VALUES (v_user,r.entity_id,r.requested_role_id,'APPROVED',coalesce(r.effective_date,current_date),r.submitted_by,now(),v_uid,r.reference) RETURNING id INTO v_mem;
      ELSE
        UPDATE entity_user_memberships SET membership_role_id=r.requested_role_id, updated_at=now() WHERE id=v_mem;
      END IF;
      IF r.request_type='PRIMARY_USER_CHANGE' AND r.target_membership_id IS NOT NULL AND r.target_membership_id <> v_mem THEN
        NULL; -- S6 amendment: the previous holder is no longer made an Authorized Representative.
      END IF;
      IF r.request_type='PRIMARY_USER_CHANGE' THEN
        -- Same routine as the direct replacement, so both routes give the same result.
        PERFORM public.entity_primary_user_replace_internal(r.entity_id, v_user, v_uid, 'access request '||r.reference);
      END IF;
      v_status := 'APPROVED';
    END IF;
  END IF;
  UPDATE entity_user_access_requests SET status=v_status, decided_by=v_uid, decided_at=now(), decision_notes=btrim(_notes),
    resulting_membership_id=v_mem, updated_at=now() WHERE id=_id;
  INSERT INTO entity_user_access_request_events(request_id,event,actor_id,notes) VALUES (_id,v_status,v_uid,_notes);
  RETURN v_status;
END $function$;
