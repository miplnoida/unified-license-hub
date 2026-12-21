CREATE OR REPLACE FUNCTION public.entity_secondary_access_end_internal(_user uuid, _entity_id uuid, _actor uuid, _source text)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  v_now timestamptz := now();
  v_other uuid;
BEGIN
  IF _user IS NULL OR _entity_id IS NULL THEN RETURN 'skipped'; END IF;

  -- Still an approved, in-date member of this institution: nothing ends.
  IF EXISTS (SELECT 1 FROM public.entity_user_memberships m
              WHERE m.user_id = _user AND m.entity_id = _entity_id AND m.status = 'APPROVED'
                AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)) THEN
    RETURN 'kept_membership';
  END IF;

  -- A Primary User link changes only through Primary User replacement.
  IF EXISTS (SELECT 1 FROM public.entity_user_access a
              WHERE a.user_id = _user AND a.entity_id = _entity_id AND a.access_type = 'primary_user' AND a.is_active) THEN
    RETURN 'kept_primary_link';
  END IF;

  UPDATE public.entity_user_access SET is_active = false, end_date = v_now
   WHERE user_id = _user AND entity_id = _entity_id AND is_active;

  -- Where the account still legitimately belongs (current, in-date access only).
  SELECT x.entity_id INTO v_other FROM (
    SELECT m.entity_id, m.effective_from AS since FROM public.entity_user_memberships m
     WHERE m.user_id = _user AND m.entity_id <> _entity_id AND m.status = 'APPROVED'
       AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)
    UNION ALL
    SELECT a.entity_id, a.start_date FROM public.entity_user_access a
     WHERE a.user_id = _user AND a.entity_id <> _entity_id AND a.is_active
       AND (a.start_date IS NULL OR a.start_date <= v_now) AND (a.end_date IS NULL OR a.end_date > v_now)
  ) x ORDER BY x.since NULLS LAST LIMIT 1;

  UPDATE public.profiles SET licensee_id = v_other, updated_at = v_now
   WHERE id = _user AND licensee_id = _entity_id;

  PERFORM public.create_audit_log(
    _actor, 'entity_secondary_access_ended', 'licensee', _entity_id::text, NULL,
    jsonb_build_object('user_id', _user, 'source', COALESCE(_source, 'direct'), 'account_now_points_to', v_other),
    NULL);

  RETURN CASE WHEN v_other IS NULL THEN 'no_institution_left' ELSE 'kept_other_institution' END;
END
$function$;

REVOKE ALL ON FUNCTION public.entity_secondary_access_end_internal(uuid, uuid, uuid, text) FROM PUBLIC, anon, authenticated;

-- Runs whenever an approved membership becomes revoked, whichever command did it
-- (approved "Remove user" request, or Revoke on Entity Memberships).
CREATE OR REPLACE FUNCTION public.trg_membership_revoked_end_access()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.status = 'REVOKED' AND OLD.status IS DISTINCT FROM 'REVOKED'
     AND COALESCE(current_setting('app.primary_user_replacement', true), '') <> 'on' THEN
    PERFORM public.entity_secondary_access_end_internal(
      NEW.user_id, NEW.entity_id, COALESCE(NEW.revoked_by, auth.uid()), COALESCE(NEW.revocation_reason, 'membership revoked'));
  END IF;
  RETURN NULL;
END
$function$;

REVOKE ALL ON FUNCTION public.trg_membership_revoked_end_access() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_membership_revoked_end_access ON public.entity_user_memberships;
CREATE TRIGGER trg_membership_revoked_end_access
AFTER UPDATE OF status ON public.entity_user_memberships
FOR EACH ROW EXECUTE FUNCTION public.trg_membership_revoked_end_access();