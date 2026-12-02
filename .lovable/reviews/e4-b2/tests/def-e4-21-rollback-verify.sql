DO $t$
DECLARE res text;
BEGIN
  EXECUTE $rb$-- Rollback of migration 0046 (DEF-E4-21 / Assign Primary User permission / S6 amendment).
-- Restores the three changed routines to the text that was live before 0046, removes the shared
-- routine and the new permission. Does not undo Primary User replacements already carried out.
-- Expected body fingerprints after running: assign_primary_user 5b1ae8c847a36add90cbcfb77f25729c, entity_access_request_decide dbf6c49a3b7315690e7867291408dcb5,
-- trg_user_dynamic_roles_action_guard 74468ce1a6b8669bdf8d7137374a4774.

CREATE OR REPLACE FUNCTION public.trg_user_dynamic_roles_action_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.assert_role_management_action('assign_role');
  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END;
$function$;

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

  SELECT * INTO v_existing FROM public.entity_user_access
   WHERE entity_id = _entity_id AND access_type='primary_user' AND is_active=true
   FOR UPDATE;

  IF FOUND AND v_existing.user_id = _user_id THEN
    RETURN jsonb_build_object('error','This user is already the active Primary User for this entity.',
      'code','ALREADY_PRIMARY','http',409);
  END IF;

  IF FOUND THEN
    UPDATE public.entity_user_access
       SET is_active = false, end_date = v_now
     WHERE id = v_existing.id;

    UPDATE public.profiles
       SET role = 'applicant',
           user_type = 'applicant',
           updated_at = v_now
     WHERE id = v_existing.user_id
       AND licensee_id = _entity_id
       AND role = 'licensee_primary';
  END IF;

  INSERT INTO public.entity_user_access (user_id, entity_id, access_type, is_active, start_date, created_by)
  VALUES (_user_id, _entity_id, 'primary_user', true, v_now, v_uid);

  UPDATE public.profiles
     SET role = 'licensee_primary',
         user_type = 'primary',
         licensee_id = _entity_id,
         updated_at = v_now
   WHERE id = _user_id;

  PERFORM public.create_audit_log(
    v_uid, 'entity_primary_user_assigned', 'licensee', _entity_id::text, NULL,
    jsonb_build_object('new_primary_user_id', _user_id,
                       'previous_primary_user_id', v_existing.user_id),
    NULL
  );

  RETURN jsonb_build_object('success', true, 'http', 200,
    'entity_id', _entity_id, 'user_id', _user_id,
    'previous_user_id', v_existing.user_id);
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
        SELECT id INTO v_auth_rep FROM entity_membership_roles WHERE key='AUTHORIZED_REPRESENTATIVE';
        UPDATE entity_user_memberships SET membership_role_id=v_auth_rep, updated_at=now() WHERE id=r.target_membership_id;
      END IF;
      v_status := 'APPROVED';
    END IF;
  END IF;
  UPDATE entity_user_access_requests SET status=v_status, decided_by=v_uid, decided_at=now(), decision_notes=btrim(_notes),
    resulting_membership_id=v_mem, updated_at=now() WHERE id=_id;
  INSERT INTO entity_user_access_request_events(request_id,event,actor_id,notes) VALUES (_id,v_status,v_uid,_notes);
  RETURN v_status;
END $function$;

DROP FUNCTION IF EXISTS public.entity_primary_user_replace_internal(uuid, uuid, uuid, text);

DELETE FROM public.sec_role_permissions WHERE permission_id IN (SELECT p.id FROM public.sec_permissions p JOIN public.sec_modules m ON m.id = p.module_id WHERE m.key = 'license_management' AND p.key = 'assign_primary_user');
DELETE FROM public.sec_permissions WHERE key = 'assign_primary_user' AND module_id = (SELECT id FROM public.sec_modules WHERE key = 'license_management');
$rb$;
  SELECT string_agg(proname || '=' || md5(prosrc), ' ' ORDER BY proname) INTO res FROM pg_proc WHERE pronamespace = 'public'::regnamespace AND proname IN ('assign_primary_user','entity_access_request_decide','trg_user_dynamic_roles_action_guard','entity_primary_user_replace_internal');
  RAISE EXCEPTION 'ROLLED BACK. % | permission rows=%', res, (SELECT count(*) FROM public.sec_permissions WHERE key = 'assign_primary_user');
END $t$;
