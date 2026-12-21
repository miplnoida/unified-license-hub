-- DEF-E3-86 (owner decision 2026-12-21): creating the account in Web Users completes the approved
-- add-user request and the person holds the role the institution asked for.
CREATE OR REPLACE FUNCTION public.entity_access_request_complete_provisioning(_request_id uuid, _membership_id uuid, _actor uuid)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE r public.entity_user_access_requests%ROWTYPE; m public.entity_user_memberships%ROWTYPE; v_email text;
BEGIN
  SELECT * INTO r FROM public.entity_user_access_requests WHERE id = _request_id FOR UPDATE;
  IF r.id IS NULL OR r.status <> 'APPROVED_PENDING_PROVISIONING' OR r.request_type <> 'ADD_USER' THEN
    RAISE EXCEPTION 'REQUEST_NOT_AWAITING_ACCOUNT: the request is not an approved add-user request waiting for an account' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO m FROM public.entity_user_memberships WHERE id = _membership_id;
  IF m.id IS NULL OR m.entity_id <> r.entity_id OR m.status <> 'APPROVED'
     OR m.membership_role_id IS DISTINCT FROM r.requested_role_id THEN
    RAISE EXCEPTION 'REQUEST_BINDING_INVALID: the access record does not match the institution and role of the request' USING ERRCODE = '42501';
  END IF;
  SELECT lower(btrim(p.email)) INTO v_email FROM public.profiles p WHERE p.id = m.user_id;
  IF v_email IS NULL OR v_email <> lower(btrim(coalesce(r.subject_email, ''))) THEN
    RAISE EXCEPTION 'REQUEST_BINDING_INVALID: the account does not hold the email address named in the request' USING ERRCODE = '42501';
  END IF;

  UPDATE public.entity_user_access_requests
     SET status = 'APPROVED', resulting_membership_id = m.id, updated_at = now()
   WHERE id = r.id;
  INSERT INTO public.entity_user_access_request_events(request_id, event, actor_id, notes)
  VALUES (r.id, 'ACCOUNT_CREATED', _actor, 'Portal account created; access granted with the requested role.');
  RETURN r.reference;
END $function$;

REVOKE ALL ON FUNCTION public.entity_access_request_complete_provisioning(uuid, uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.entity_access_request_complete_provisioning(uuid, uuid, uuid) TO service_role;