-- S6 v3 (revised) - portal access requests: one fail-closed authority rule for review and decision
-- (DEF-E4-06). NOT APPLIED - awaiting execution approval.
-- v3 additions: target membership and requested role validated against the request's institution;
-- staff / protected accounts never provisioned as institution users; requester, reviewer and decider all
-- different; nobody acts on an institution they belong to; missing institution refused; every check
-- refuses on a missing value. The body of both commands is otherwise the live text of 2026-12-02.
-- Shared helpers (identical text in S2 v3 and S6 v3, so either can be applied alone).
CREATE OR REPLACE FUNCTION public.sec_user_regulators(_user_id uuid)
RETURNS uuid[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT COALESCE(array_agg(DISTINCT s.x), '{}'::uuid[]) FROM (
    SELECT p.regulator_id AS x FROM public.profiles p WHERE p.id = _user_id AND p.regulator_id IS NOT NULL
    UNION
    SELECT sp.regulator_id FROM public.staff_portfolios sp
     WHERE sp.user_id = _user_id AND sp.regulator_id IS NOT NULL
       AND lower(COALESCE(sp.status, '')) = 'active'
       AND sp.effective_from <= now()
       AND (sp.effective_to IS NULL OR sp.effective_to > now())
  ) s;
$fn$;

-- STRICT scope (owner decision 2 Dec 2026): an actor with no regulator assignment reaches nobody,
-- and a target with no resolvable regulator is reachable only by a Super Administrator.
CREATE OR REPLACE FUNCTION public.sec_actor_covers_regulators(_actor uuid, _regulators uuid[])
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT _actor IS NOT NULL AND (public.is_super_admin(_actor)
      OR (cardinality(public.sec_user_regulators(_actor)) > 0
          AND cardinality(COALESCE(_regulators, '{}'::uuid[])) > 0
          AND _regulators <@ public.sec_user_regulators(_actor)));
$fn$;

-- v3 correction: licensees.lead_regulator_id holds an OFFICER (a user), not a regulator, so it is never
-- used for scope. An institution's regulators come from the existing canonical rule
-- entity_regulator_bodies (supervision assignment, sector, reporting obligations; active regulators only).
CREATE OR REPLACE FUNCTION public.sec_entity_regulators(_entity_id uuid)
RETURNS uuid[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT COALESCE(array_agg(DISTINCT (e->>'regulator_id')::uuid), '{}'::uuid[])
    FROM jsonb_array_elements(COALESCE(public.entity_regulator_bodies(_entity_id, CURRENT_DATE), '[]'::jsonb)) e
   WHERE _entity_id IS NOT NULL AND NULLIF(e->>'regulator_id', '') IS NOT NULL;
$fn$;

-- Owner decision 2 Dec 2026: an institution is in an actor's scope only when the actor is assigned to
-- EVERY one of its regulators.
-- An institution with no resolvable regulator, or an actor with none, is Super-Administrator-only.
CREATE OR REPLACE FUNCTION public.sec_actor_covers_entity(_actor uuid, _entity_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT _actor IS NOT NULL AND _entity_id IS NOT NULL
     AND EXISTS (SELECT 1 FROM public.licensees l WHERE l.id = _entity_id)
     AND (public.is_super_admin(_actor)
          OR (cardinality(public.sec_entity_regulators(_entity_id)) > 0
              AND public.sec_entity_regulators(_entity_id) <@ public.sec_user_regulators(_actor)));
$fn$;

REVOKE ALL ON FUNCTION public.sec_user_regulators(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.sec_actor_covers_regulators(uuid, uuid[]) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.sec_entity_regulators(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.sec_actor_covers_entity(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sec_user_regulators(uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.sec_actor_covers_regulators(uuid, uuid[]) TO service_role;
GRANT EXECUTE ON FUNCTION public.sec_entity_regulators(uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.sec_actor_covers_entity(uuid, uuid) TO service_role;

-- One authority rule for review and decision. Every check fails closed (a missing value refuses).
CREATE OR REPLACE FUNCTION public.entity_access_request_authority(_actor uuid, _id uuid, _stage text)
RETURNS void LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE r public.entity_user_access_requests%ROWTYPE; v_found boolean; v_primary boolean; v_subject uuid; v_target_user uuid;
BEGIN
  IF _actor IS NULL THEN RAISE EXCEPTION 'Authentication required' USING ERRCODE='42501'; END IF;
  IF _stage IS NULL OR _stage NOT IN ('review','decide') THEN RAISE EXCEPTION 'Unknown stage' USING ERRCODE='22023'; END IF;
  SELECT * INTO r FROM public.entity_user_access_requests WHERE id = _id;
  IF r.id IS NULL THEN RAISE EXCEPTION 'Request not found' USING ERRCODE='22023'; END IF;

  -- 1. Permission for this stage.
  IF NOT COALESCE(public.is_super_admin(_actor)
       OR (public.is_internal_staff(_actor)
           AND public.has_permission(_actor, 'license_management', CASE _stage WHEN 'review' THEN 'workflow_action' ELSE 'approve' END)), false) THEN
    RAISE EXCEPTION 'You do not have permission to % portal access requests', _stage USING ERRCODE='42501';
  END IF;

  -- 2. The institution must exist.
  SELECT true INTO v_found FROM public.licensees l WHERE l.id = r.entity_id;
  IF r.entity_id IS NULL OR v_found IS NOT TRUE THEN
    RAISE EXCEPTION 'The request has no valid institution' USING ERRCODE='42501';
  END IF;

  -- 3. Regulator scope (strict: an institution with no resolvable regulator is Super-Administrator-only).
  IF NOT COALESCE(public.sec_actor_covers_entity(_actor, r.entity_id), false) THEN
    RAISE EXCEPTION 'This institution is outside your regulator scope' USING ERRCODE='42501';
  END IF;

  -- 4. Institution-level restriction: nobody acts on an institution they belong to.
  IF EXISTS (SELECT 1 FROM public.entity_user_memberships m WHERE m.user_id = _actor AND m.entity_id = r.entity_id AND m.status = 'APPROVED')
     OR EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _actor AND p.licensee_id = r.entity_id) THEN
    RAISE EXCEPTION 'You cannot act on a request for an institution you belong to' USING ERRCODE='42501';
  END IF;

  -- 5. Requester, reviewer and decider are three different people.
  IF r.submitted_by IS NULL OR r.submitted_by = _actor THEN
    RAISE EXCEPTION 'The requester cannot review or decide' USING ERRCODE='42501';
  END IF;
  IF _stage = 'decide' THEN
    IF r.reviewed_by IS NULL THEN RAISE EXCEPTION 'Request must be reviewed before a decision' USING ERRCODE='42501'; END IF;
    IF r.reviewed_by = _actor THEN RAISE EXCEPTION 'The reviewing officer cannot also decide (maker-checker)' USING ERRCODE='42501'; END IF;
    IF r.reviewed_by = r.submitted_by THEN RAISE EXCEPTION 'The requester cannot also be the reviewer' USING ERRCODE='42501'; END IF;
  END IF;

  -- 6. Any target membership must belong to the request's institution.
  IF r.request_type IN ('CHANGE_ROLE','REMOVE_USER') AND r.target_membership_id IS NULL THEN
    RAISE EXCEPTION 'The request has no target user' USING ERRCODE='42501';
  END IF;
  IF r.target_membership_id IS NOT NULL THEN
    SELECT m.user_id INTO v_target_user FROM public.entity_user_memberships m
     WHERE m.id = r.target_membership_id AND m.entity_id = r.entity_id;
    IF v_target_user IS NULL THEN
      RAISE EXCEPTION 'The target user does not belong to this institution' USING ERRCODE='42501';
    END IF;
  END IF;

  -- 7. The requested role must be a valid, active role of the right kind.
  IF r.request_type IN ('ADD_USER','CHANGE_ROLE','PRIMARY_USER_CHANGE') THEN
    SELECT mr.is_primary_representative INTO v_primary FROM public.entity_membership_roles mr
     WHERE mr.id = r.requested_role_id AND mr.is_active;
    IF v_primary IS NULL THEN RAISE EXCEPTION 'The requested role is not valid' USING ERRCODE='42501'; END IF;
    IF v_primary IS DISTINCT FROM (r.request_type = 'PRIMARY_USER_CHANGE') THEN
      RAISE EXCEPTION 'The requested role does not match the request type' USING ERRCODE='42501';
    END IF;
  ELSIF r.request_type <> 'REMOVE_USER' THEN
    RAISE EXCEPTION 'Unknown request type' USING ERRCODE='42501';
  END IF;

  -- 8. Staff and protected accounts are never given institution membership.
  IF r.request_type IN ('ADD_USER','PRIMARY_USER_CHANGE') THEN
    IF COALESCE(btrim(r.subject_email), '') = '' THEN RAISE EXCEPTION 'The request has no subject email' USING ERRCODE='42501'; END IF;
    SELECT p.id INTO v_subject FROM public.profiles p WHERE lower(p.email) = lower(r.subject_email) LIMIT 1;
    IF v_subject IS NOT NULL AND public.is_internal_staff(v_subject) THEN
      RAISE EXCEPTION 'A staff account cannot be made an institution user' USING ERRCODE='42501';
    END IF;
  END IF;
  IF r.request_type = 'CHANGE_ROLE' AND v_target_user IS NOT NULL AND public.is_internal_staff(v_target_user) THEN
    RAISE EXCEPTION 'A staff account cannot be made an institution user' USING ERRCODE='42501';
  END IF;
END $fn$;
REVOKE ALL ON FUNCTION public.entity_access_request_authority(uuid, uuid, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.entity_access_request_authority(uuid, uuid, text) TO service_role;

CREATE OR REPLACE FUNCTION public.entity_access_request_review(_id uuid, _recommendation text, _notes text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_entity uuid;
BEGIN
  PERFORM public.entity_access_request_authority(v_uid, _id, 'review');
  IF _recommendation NOT IN ('APPROVE','REJECT') OR coalesce(btrim(_notes),'')='' THEN RAISE EXCEPTION 'Recommendation and notes are required'; END IF;
  UPDATE entity_user_access_requests SET status='UNDER_REVIEW', reviewed_by=v_uid, reviewed_at=now(),
    review_recommendation=_recommendation, review_notes=btrim(_notes), updated_at=now()
   WHERE id=_id AND status='SUBMITTED';
  IF NOT FOUND THEN RAISE EXCEPTION 'Request is not awaiting review'; END IF;
  INSERT INTO entity_user_access_request_events(request_id,event,actor_id,notes) VALUES (_id,'REVIEWED_'||_recommendation,v_uid,_notes);
END $function$;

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
