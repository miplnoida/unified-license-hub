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
END $function$

