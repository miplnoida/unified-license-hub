-- N1 / DEF-E4-49: account matching for access-request approval.
CREATE OR REPLACE FUNCTION public.entity_access_request_resolve_account(_entity_id uuid, _subject_email text)
RETURNS uuid LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_email text := lower(btrim(coalesce(_subject_email, ''))); v_n int; v_user uuid; v_status text; v_ok boolean;
BEGIN
  IF v_email = '' OR _entity_id IS NULL THEN
    RAISE EXCEPTION 'REQUEST_BINDING_INVALID: the request does not name an institution and an email address' USING ERRCODE = '42501';
  END IF;
  SELECT count(*) INTO v_n FROM public.profiles p WHERE lower(btrim(p.email)) = v_email;
  IF v_n = 0 THEN
    -- No account: nobody is attached. Provisioning is only through Web Users.
    IF EXISTS (SELECT 1 FROM auth.users u WHERE lower(u.email) = v_email) THEN
      RAISE EXCEPTION 'ACCOUNT_NOT_ELIGIBLE: an account with this address exists but is not an institution user account; confirm the person''s identity and provision access through Web Users'
        USING ERRCODE = '42501';
    END IF;
    RETURN NULL;
  END IF;
  IF v_n > 1 THEN
    RAISE EXCEPTION 'AMBIGUOUS_ACCOUNT: more than one account holds this address; resolve the duplicate before approving' USING ERRCODE = '42501';
  END IF;
  SELECT p.id, p.status INTO v_user, v_status FROM public.profiles p WHERE lower(btrim(p.email)) = v_email;
  IF v_status IS DISTINCT FROM 'active' THEN
    RAISE EXCEPTION 'ACCOUNT_NOT_ACTIVE: the matching account is not active' USING ERRCODE = '42501';
  END IF;
  SELECT (u.email_confirmed_at IS NOT NULL AND u.deleted_at IS NULL
          AND (u.banned_until IS NULL OR u.banned_until <= now()))
    INTO v_ok FROM auth.users u WHERE u.id = v_user AND lower(u.email) = v_email;
  IF NOT COALESCE(v_ok, false) OR (SELECT count(*) FROM auth.users u WHERE lower(u.email) = v_email) <> 1 THEN
    RAISE EXCEPTION 'EMAIL_NOT_VERIFIED: the matching account does not have a confirmed, usable sign-in for this address' USING ERRCODE = '42501';
  END IF;
  -- Ownership proof: confirmation alone is not proof. The account must already belong to this
  -- institution, or its holder must have passed an emailed sign-in code for this address.
  IF NOT (
       EXISTS (SELECT 1 FROM public.entity_user_access a
                WHERE a.user_id = v_user AND a.entity_id = _entity_id AND a.is_active)
    OR EXISTS (SELECT 1 FROM public.entity_user_memberships m
                WHERE m.user_id = v_user AND m.entity_id = _entity_id AND m.status = 'APPROVED'
                  AND (m.effective_to IS NULL OR m.effective_to > now()))
    OR EXISTS (SELECT 1 FROM public.otp_verifications o
                WHERE lower(o.user_email) = v_email AND o.purpose = 'login_2fa' AND o.verified_at IS NOT NULL)
  ) THEN
    RAISE EXCEPTION 'ACCOUNT_OWNERSHIP_NOT_VERIFIED: the account holding this address has not proven ownership of it; confirm the person''s identity and provision access through Web Users'
      USING ERRCODE = '42501';
  END IF;
  RETURN v_user;
END $$;
REVOKE ALL ON FUNCTION public.entity_access_request_resolve_account(uuid, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.entity_access_request_resolve_account(uuid, text) TO service_role;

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
    -- N1 / DEF-E4-49: request binding and account matching. Refuses ambiguous, inactive, unconfirmed
    -- and unproven matches; returns NULL only when no account exists at all.
    IF r.requested_role_id IS NULL OR NOT EXISTS (
         SELECT 1 FROM public.entity_membership_roles mr WHERE mr.id = r.requested_role_id AND mr.is_active)
       OR NOT EXISTS (SELECT 1 FROM public.licensees l WHERE l.id = r.entity_id AND l.merged_into_entity_id IS NULL) THEN
      RAISE EXCEPTION 'REQUEST_BINDING_INVALID: the institution or requested role of this request is no longer valid' USING ERRCODE = '42501';
    END IF;
    v_user := public.entity_access_request_resolve_account(r.entity_id, r.subject_email);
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

-- Self-verification (read-only helper calls). Any failed assertion aborts the migration.
DO $$
DECLARE v_ent uuid; v_other uuid; v_email text; v_uid uuid; v_got uuid; v_hit boolean;
BEGIN
  -- T1: no account at all -> nobody attached.
  SELECT id INTO v_ent FROM public.licensees WHERE merged_into_entity_id IS NULL LIMIT 1;
  IF public.entity_access_request_resolve_account(v_ent, 'nobody-' || gen_random_uuid()::text || '@qa.olras.invalid') IS NOT NULL THEN
    RAISE EXCEPTION 'SELFTEST T1 failed'; END IF;

  -- An active, confirmed, unique account already linked to an institution.
  SELECT a.entity_id, lower(p.email), p.id INTO v_ent, v_email, v_uid
    FROM public.entity_user_access a JOIN public.profiles p ON p.id = a.user_id AND p.status = 'active'
    JOIN auth.users u ON u.id = p.id AND lower(u.email) = lower(p.email) AND u.email_confirmed_at IS NOT NULL
         AND u.deleted_at IS NULL AND (u.banned_until IS NULL OR u.banned_until <= now())
   WHERE a.is_active
     AND (SELECT count(*) FROM public.profiles p2 WHERE lower(btrim(p2.email)) = lower(p.email)) = 1
     AND NOT EXISTS (SELECT 1 FROM public.otp_verifications o WHERE lower(o.user_email) = lower(p.email)
                      AND o.purpose = 'login_2fa' AND o.verified_at IS NOT NULL)
   LIMIT 1;
  IF v_uid IS NOT NULL THEN
    -- T2: attached for its own institution.
    v_got := public.entity_access_request_resolve_account(v_ent, v_email);
    IF v_got IS DISTINCT FROM v_uid THEN RAISE EXCEPTION 'SELFTEST T2 failed'; END IF;
    -- T3: the same account is refused for an institution it has no link to.
    SELECT l.id INTO v_other FROM public.licensees l
     WHERE l.merged_into_entity_id IS NULL AND l.id <> v_ent
       AND NOT EXISTS (SELECT 1 FROM public.entity_user_access a WHERE a.user_id = v_uid AND a.entity_id = l.id AND a.is_active)
       AND NOT EXISTS (SELECT 1 FROM public.entity_user_memberships m WHERE m.user_id = v_uid AND m.entity_id = l.id AND m.status = 'APPROVED')
     LIMIT 1;
    v_hit := false;
    BEGIN PERFORM public.entity_access_request_resolve_account(v_other, v_email);
    EXCEPTION WHEN insufficient_privilege THEN v_hit := SQLERRM LIKE 'ACCOUNT_OWNERSHIP_NOT_VERIFIED%'; END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST T3 failed'; END IF;
  END IF;

  -- T4: an inactive account is refused.
  SELECT lower(p.email) INTO v_email FROM public.profiles p
   WHERE p.status = 'inactive' AND p.email IS NOT NULL
     AND (SELECT count(*) FROM public.profiles p2 WHERE lower(btrim(p2.email)) = lower(btrim(p.email))) = 1 LIMIT 1;
  IF v_email IS NOT NULL THEN
    v_hit := false;
    BEGIN PERFORM public.entity_access_request_resolve_account(v_ent, v_email);
    EXCEPTION WHEN insufficient_privilege THEN v_hit := SQLERRM LIKE 'ACCOUNT_NOT_ACTIVE%'; END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST T4 failed'; END IF;
  END IF;

  -- T5: a request without an address is refused.
  v_hit := false;
  BEGIN PERFORM public.entity_access_request_resolve_account(v_ent, '');
  EXCEPTION WHEN insufficient_privilege THEN v_hit := SQLERRM LIKE 'REQUEST_BINDING_INVALID%'; END;
  IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST T5 failed'; END IF;
END $$;