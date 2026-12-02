# S6 - Portal access requests: permission and regulator scope

Status: prepared, NOT executed. Defects: DEF-E4-06. Prepared 2 Dec 2026. Executes only on your separate approval of this item.

## Dependencies
- None for the statement (helpers are included). The two review and two decision buttons on the Access Requests screen get real hiding in the same release (app change, prepared after approval).
- Maker-checker rule (decider differs from reviewer) is kept as is.

## Operational impact
- Review needs the licensing "workflow action" permission and decision needs the licensing "approve" permission (internal staff only), and the request's institution must sit inside the officer's regulators (strict). Under today's data (1 institution with a lead regulator, 3 staff with a regulator portfolio) only Super Administrators can review or decide until regulators are assigned - same transition as S2.
- No request row is changed.

## Test cases (run inside one rolled-back transaction on synthetic QA accounts, then a post-check that no row changed)
1. Internal staff without the licensing permissions: review -> refused; decide -> refused. Holder of workflow action but not approve: review allowed in scope, decide refused.
2. Permission holder, institution outside scope -> refused; inside scope -> allowed.
3. Same officer reviews then decides -> refused (existing rule).
4. Super Administrator -> allowed.
5. Institution Primary User submit path unchanged.
6. Post-check: request and membership counts equal the before-snapshot.

## Complete statement (`sql/v2/s6-entity-access-request-authority.sql`)
```sql
-- S6 - portal access requests: permission and regulator scope on review and decision (DEF-E4-06). NOT APPLIED.
-- Only the first check and one scope check are new; everything else is the live text of 2026-12-02.
-- Shared helpers (idempotent; identical text in S2 and S6 so either can be applied alone).
CREATE OR REPLACE FUNCTION public.sec_user_regulators(_user_id uuid)
RETURNS uuid[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT COALESCE(array_agg(DISTINCT s.x), '{}'::uuid[]) FROM (
    SELECT p.regulator_id AS x FROM public.profiles p WHERE p.id = _user_id AND p.regulator_id IS NOT NULL
    UNION
    SELECT sp.regulator_id FROM public.staff_portfolios sp
     WHERE sp.user_id = _user_id AND sp.regulator_id IS NOT NULL
       AND lower(COALESCE(sp.status, 'active')) = 'active'
       AND (sp.effective_to IS NULL OR sp.effective_to > now())
    UNION
    SELECT l.lead_regulator_id FROM public.profiles p JOIN public.licensees l ON l.id = p.licensee_id
     WHERE p.id = _user_id AND l.lead_regulator_id IS NOT NULL
  ) s;
$fn$;

-- STRICT scope (owner decision 2 Dec 2026): an actor with no regulator assignment reaches nobody,
-- and a target with no resolvable regulator is reachable only by a Super Administrator.
CREATE OR REPLACE FUNCTION public.sec_actor_covers_regulators(_actor uuid, _regulators uuid[])
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT public.is_super_admin(_actor)
      OR (cardinality(public.sec_user_regulators(_actor)) > 0
          AND cardinality(COALESCE(_regulators, '{}'::uuid[])) > 0
          AND _regulators <@ public.sec_user_regulators(_actor));
$fn$;

REVOKE ALL ON FUNCTION public.sec_user_regulators(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.sec_actor_covers_regulators(uuid, uuid[]) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sec_user_regulators(uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.sec_actor_covers_regulators(uuid, uuid[]) TO service_role;

CREATE OR REPLACE FUNCTION public.entity_access_request_review(_id uuid, _recommendation text, _notes text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_entity uuid;
BEGIN
  IF NOT (public.is_super_admin(v_uid) OR (public.is_internal_staff(v_uid) AND public.has_permission(v_uid,'license_management','workflow_action'))) THEN RAISE EXCEPTION 'You do not have permission to review portal access requests' USING ERRCODE='42501'; END IF;
  IF _recommendation NOT IN ('APPROVE','REJECT') OR coalesce(btrim(_notes),'')='' THEN RAISE EXCEPTION 'Recommendation and notes are required'; END IF;
  SELECT entity_id INTO v_entity FROM entity_user_access_requests WHERE id=_id;
  IF v_entity IS NOT NULL AND NOT public.sec_actor_covers_regulators(v_uid, ARRAY(SELECT l.lead_regulator_id FROM licensees l WHERE l.id=v_entity AND l.lead_regulator_id IS NOT NULL)) THEN
    RAISE EXCEPTION 'This institution is outside your regulator scope' USING ERRCODE='42501'; END IF;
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
  IF NOT (public.is_super_admin(v_uid) OR (public.is_internal_staff(v_uid) AND public.has_permission(v_uid,'license_management','approve'))) THEN RAISE EXCEPTION 'You do not have permission to decide portal access requests' USING ERRCODE='42501'; END IF;
  IF coalesce(btrim(_notes),'')='' THEN RAISE EXCEPTION 'Decision notes are required'; END IF;
  SELECT * INTO r FROM entity_user_access_requests WHERE id=_id FOR UPDATE;
  IF r.id IS NULL OR r.status <> 'UNDER_REVIEW' THEN RAISE EXCEPTION 'Request must be reviewed before a decision'; END IF;
  IF NOT public.sec_actor_covers_regulators(v_uid, ARRAY(SELECT l.lead_regulator_id FROM licensees l WHERE l.id=r.entity_id AND l.lead_regulator_id IS NOT NULL)) THEN
    RAISE EXCEPTION 'This institution is outside your regulator scope' USING ERRCODE='42501'; END IF;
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
```

## Undo (`sql/v2/s6-entity-access-request-authority.rollback.sql`)
```sql
-- Undo S6: live definitions of 2026-12-02. Shared helpers are dropped only if S2 is not applied.
CREATE OR REPLACE FUNCTION public.entity_access_request_review(_id uuid, _recommendation text, _notes text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid();
BEGIN
  IF NOT (public.is_internal_staff(v_uid) OR public.is_super_admin(v_uid)) THEN RAISE EXCEPTION 'Regulator staff only' USING ERRCODE='42501'; END IF;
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
  IF NOT (public.is_internal_staff(v_uid) OR public.is_super_admin(v_uid)) THEN RAISE EXCEPTION 'Regulator staff only' USING ERRCODE='42501'; END IF;
  IF coalesce(btrim(_notes),'')='' THEN RAISE EXCEPTION 'Decision notes are required'; END IF;
  SELECT * INTO r FROM entity_user_access_requests WHERE id=_id FOR UPDATE;
  IF r.id IS NULL OR r.status <> 'UNDER_REVIEW' THEN RAISE EXCEPTION 'Request must be reviewed before a decision'; END IF;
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

-- DROP FUNCTION IF EXISTS public.sec_actor_covers_regulators(uuid, uuid[]);
-- DROP FUNCTION IF EXISTS public.sec_user_regulators(uuid);
```
