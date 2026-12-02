-- DEF-E4-21 PROPOSED, NOT APPLIED, NOT YET TESTED. Requires S16 (ended links) to be applied with it.
-- Open point: the dynamic-role writes pass through the role-assignment guard, which checks the
-- signed-in officer's own role_management.assign_role permission (see def-e4-21 review).
CREATE OR REPLACE FUNCTION public.assign_primary_user(_entity_id uuid, _user_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_now timestamptz := now();
  v_existing record;
  v_other_primary uuid;
  v_other_secondary uuid;
  v_outcome text;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('error','Not authenticated','code','UNAUTHORIZED','http',401);
  END IF;
  IF NOT (public.has_role(v_uid,'super_admin'::app_role) OR public.has_role(v_uid,'admin'::app_role)) THEN
    RETURN jsonb_build_object('error','Admin only','code','FORBIDDEN','http',403);
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.licensees WHERE id = _entity_id) THEN
    RETURN jsonb_build_object('error','Entity not found','code','ENTITY_NOT_FOUND','http',404);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = _user_id) THEN
    RETURN jsonb_build_object('error','User not found','code','USER_NOT_FOUND','http',404);
  END IF;

  -- S13 v3: scope. Same strict rule as S2/S6 (owner decision 2 Dec 2026): a built-in administrator
  -- who is not a Super Administrator may act only on an institution ALL of whose regulators
  -- (entity_regulator_bodies) are inside their own active, in-date regulators. An institution with
  -- no resolvable regulator is Super-Administrator-only. licensees.lead_regulator_id is an officer
  -- id and is never used for scope.
  IF NOT public.sec_actor_covers_entity(v_uid, _entity_id) THEN
    RETURN jsonb_build_object('error','This institution is outside your regulator scope','code','ENTITY_OUT_OF_SCOPE','http',403);
  END IF;
  IF EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _user_id
              AND (p.user_type = 'employee'
                   OR (p.licensee_id IS NOT NULL AND p.licensee_id <> _entity_id)))
     OR EXISTS (SELECT 1 FROM public.user_roles ur WHERE ur.user_id = _user_id
                 AND ur.role::text NOT IN ('applicant','pre_licensee','licensee_primary','licensee_secondary'))
     OR EXISTS (SELECT 1 FROM public.sec_user_roles ur WHERE ur.user_id = _user_id AND ur.status = 'active'
                 AND public.sec_role_is_protected(ur.role_id)) THEN
    RETURN jsonb_build_object('error','This account cannot be made a Primary User of this institution','code','TARGET_NOT_ELIGIBLE','http',409);
  END IF;

  -- DEF-E4-21: one replacement per institution at a time, then a fixed lock order on the two
  -- accounts so two replacements can never wait on each other.
  PERFORM pg_advisory_xact_lock(hashtextextended('assign_primary_user:' || _entity_id::text, 0));

  SELECT * INTO v_existing FROM public.entity_user_access
   WHERE entity_id = _entity_id AND access_type='primary_user' AND is_active=true
   FOR UPDATE;

  IF FOUND AND v_existing.user_id = _user_id THEN
    RETURN jsonb_build_object('error','This user is already the active Primary User for this entity.',
      'code','ALREADY_PRIMARY','http',409);
  END IF;

  PERFORM 1 FROM public.profiles
   WHERE id IN (_user_id, v_existing.user_id) ORDER BY id FOR UPDATE;

  IF v_existing.id IS NOT NULL THEN
    -- 1. End only this institution's Primary link.
    UPDATE public.entity_user_access
       SET is_active = false, end_date = v_now
     WHERE id = v_existing.id;

    -- 2. What the outgoing user still legitimately holds, read before any profile change.
    SELECT a.entity_id INTO v_other_primary FROM public.entity_user_access a
     WHERE a.user_id = v_existing.user_id AND a.is_active AND a.access_type = 'primary_user'
     ORDER BY a.start_date LIMIT 1;
    SELECT a.entity_id INTO v_other_secondary FROM public.entity_user_access a
     WHERE a.user_id = v_existing.user_id AND a.is_active AND a.access_type <> 'primary_user'
     ORDER BY a.start_date LIMIT 1;

    -- 3. Profile label follows the remaining access. Account type only takes
    --    employee / primary / secondary; 'primary' is what every public applicant carries.
    IF v_other_primary IS NOT NULL THEN
      v_outcome := 'kept_primary_elsewhere';
      UPDATE public.profiles SET licensee_id = v_other_primary, updated_at = v_now
       WHERE id = v_existing.user_id AND licensee_id = _entity_id;
    ELSIF v_other_secondary IS NOT NULL THEN
      v_outcome := 'kept_secondary_access';
      UPDATE public.profiles
         SET role = 'licensee_secondary', user_type = 'secondary', licensee_id = v_other_secondary, updated_at = v_now
       WHERE id = v_existing.user_id AND licensee_id = _entity_id;
    ELSE
      v_outcome := 'became_applicant';
      UPDATE public.profiles
         SET role = 'applicant', user_type = 'primary', licensee_id = NULL, updated_at = v_now
       WHERE id = v_existing.user_id AND licensee_id = _entity_id;
    END IF;

    -- 4. Every role store follows the same result.
    IF v_other_primary IS NULL THEN
      DELETE FROM public.user_roles WHERE user_id = v_existing.user_id AND role = 'licensee_primary'::app_role;
      UPDATE public.sec_user_roles ur SET status = 'inactive', effective_until = v_now
       WHERE ur.user_id = v_existing.user_id AND ur.status = 'active'
         AND ur.role_id IN (SELECT id FROM public.sec_roles WHERE name = 'Licensee Primary User');
      IF v_other_secondary IS NULL THEN
        DELETE FROM public.user_roles WHERE user_id = v_existing.user_id AND role = 'licensee_secondary'::app_role;
        UPDATE public.sec_user_roles ur SET status = 'inactive', effective_until = v_now
         WHERE ur.user_id = v_existing.user_id AND ur.status = 'active'
           AND ur.role_id IN (SELECT id FROM public.sec_roles WHERE name = 'Licensee Secondary User');
        DELETE FROM public.user_dynamic_roles d USING public.roles r
         WHERE d.role_id = r.id AND d.user_id = v_existing.user_id AND r.name = 'Regulated Entity User';
        INSERT INTO public.user_roles (user_id, role) VALUES (v_existing.user_id, 'applicant'::app_role)
        ON CONFLICT (user_id, role) DO NOTHING;
      ELSE
        INSERT INTO public.user_roles (user_id, role) VALUES (v_existing.user_id, 'licensee_secondary'::app_role)
        ON CONFLICT (user_id, role) DO NOTHING;
      END IF;
    END IF;
  END IF;

  -- 5. Incoming user: an existing non-Primary link to this institution is replaced by the Primary link.
  UPDATE public.entity_user_access SET is_active = false, end_date = v_now
   WHERE user_id = _user_id AND entity_id = _entity_id AND is_active AND access_type <> 'primary_user';

  INSERT INTO public.entity_user_access (user_id, entity_id, access_type, is_active, start_date, created_by)
  VALUES (_user_id, _entity_id, 'primary_user', true, v_now, v_uid);

  UPDATE public.profiles
     SET role = 'licensee_primary', user_type = 'primary', licensee_id = _entity_id, updated_at = v_now
   WHERE id = _user_id;

  -- Same assignments a Primary User receives at licence approval.
  INSERT INTO public.user_roles (user_id, role) VALUES (_user_id, 'licensee_primary'::app_role)
  ON CONFLICT (user_id, role) DO NOTHING;
  PERFORM public.seed_external_portal_defaults(_user_id, _entity_id, 'licensee_primary'::app_role, v_uid);

  PERFORM public.create_audit_log(
    v_uid, 'entity_primary_user_assigned', 'licensee', _entity_id::text, NULL,
    jsonb_build_object('new_primary_user_id', _user_id,
                       'previous_primary_user_id', v_existing.user_id,
                       'previous_primary_outcome', v_outcome),
    NULL
  );

  RETURN jsonb_build_object('success', true, 'http', 200,
    'entity_id', _entity_id, 'user_id', _user_id,
    'previous_user_id', v_existing.user_id);
END;
$function$;
