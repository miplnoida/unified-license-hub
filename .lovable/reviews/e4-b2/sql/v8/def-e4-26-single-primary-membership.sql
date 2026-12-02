-- DEF-E4-26 (NOT APPLIED - for owner approval). One active Primary User per institution, enforced in the
-- membership store as well. The link store already has this rule (uniq_active_primary_per_entity).
-- Refuses a new approved Primary membership (insert, approval of a request, or a role change) when another
-- account already holds the institution's Primary User position in either store. The shared replacement
-- routine is exempt through its existing transaction flag. Existing rows are not changed or re-checked;
-- the one institution that already has two approved Primary memberships is left as it is.
CREATE OR REPLACE FUNCTION public.trg_single_primary_membership()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_primary boolean;
BEGIN
  IF NEW.status IS DISTINCT FROM 'APPROVED' THEN RETURN NEW; END IF;
  SELECT r.is_primary_representative INTO v_primary FROM public.entity_membership_roles r WHERE r.id = NEW.membership_role_id;
  IF NOT COALESCE(v_primary, false) THEN RETURN NEW; END IF;
  -- Already the approved holder: an unrelated edit of the same row.
  IF TG_OP = 'UPDATE' AND OLD.status = 'APPROVED' AND OLD.membership_role_id = NEW.membership_role_id
     AND OLD.entity_id = NEW.entity_id AND OLD.user_id = NEW.user_id THEN RETURN NEW; END IF;
  -- The authorised replacement routine ends the outgoing holder itself.
  IF COALESCE(current_setting('app.primary_user_replacement', true), '') = 'on' THEN RETURN NEW; END IF;
  -- Same lock as the replacement routine, so two simultaneous attempts cannot both pass.
  PERFORM pg_advisory_xact_lock(hashtextextended('assign_primary_user:' || NEW.entity_id::text, 0));
  IF EXISTS (SELECT 1 FROM public.entity_user_memberships m
               JOIN public.entity_membership_roles r ON r.id = m.membership_role_id
              WHERE m.entity_id = NEW.entity_id AND m.user_id <> NEW.user_id AND m.id <> NEW.id
                AND m.status = 'APPROVED' AND r.is_primary_representative
                AND (m.effective_to IS NULL OR m.effective_to > now()))
     OR EXISTS (SELECT 1 FROM public.entity_user_access a
                 WHERE a.entity_id = NEW.entity_id AND a.user_id <> NEW.user_id
                   AND a.access_type = 'primary_user' AND a.is_active) THEN
    RAISE EXCEPTION 'PRIMARY_USER_EXISTS: this institution already has a Primary User; use the Primary User change process'
      USING ERRCODE = '23505';
  END IF;
  RETURN NEW;
END $function$;
REVOKE ALL ON FUNCTION public.trg_single_primary_membership() FROM PUBLIC, anon, authenticated;
CREATE TRIGGER trg_single_primary_membership
  BEFORE INSERT OR UPDATE OF status, membership_role_id, entity_id, user_id ON public.entity_user_memberships
  FOR EACH ROW EXECUTE FUNCTION public.trg_single_primary_membership();
