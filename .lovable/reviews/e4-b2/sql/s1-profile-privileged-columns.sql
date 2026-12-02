-- S1 - a signed-in user can no longer change the privileged fields of a profile by a direct table write
-- (DEF-E4-08, Critical). NOT APPLIED.
-- SECURITY INVOKER on purpose: current_user must be the caller's database role, so that writes made
-- inside existing server commands (which run as their owner) and by backend functions are unaffected.
CREATE OR REPLACE FUNCTION public.trg_profiles_protect_privileged_columns()
RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public' AS $fn$
DECLARE uid uuid := auth.uid();
BEGIN
  IF current_user NOT IN ('authenticated', 'anon') OR uid IS NULL THEN RETURN NEW; END IF;
  IF NEW.role IS NOT DISTINCT FROM OLD.role
     AND NEW.user_type IS NOT DISTINCT FROM OLD.user_type
     AND NEW.licensee_id IS NOT DISTINCT FROM OLD.licensee_id
     AND NEW.role_id IS NOT DISTINCT FROM OLD.role_id
     AND NEW.status IS NOT DISTINCT FROM OLD.status
     AND NEW.email IS NOT DISTINCT FROM OLD.email
     AND NEW.regulator_id IS NOT DISTINCT FROM OLD.regulator_id THEN
    RETURN NEW;
  END IF;
  IF public.is_super_admin(uid) THEN RETURN NEW; END IF;
  -- Existing Employee Management edit: an account administrator may set another account's regulator only.
  IF uid <> OLD.id
     AND public.has_permission(uid, 'user_management', 'edit')
     AND NEW.role IS NOT DISTINCT FROM OLD.role
     AND NEW.user_type IS NOT DISTINCT FROM OLD.user_type
     AND NEW.licensee_id IS NOT DISTINCT FROM OLD.licensee_id
     AND NEW.role_id IS NOT DISTINCT FROM OLD.role_id
     AND NEW.status IS NOT DISTINCT FROM OLD.status
     AND NEW.email IS NOT DISTINCT FROM OLD.email THEN
    RETURN NEW;
  END IF;
  RAISE EXCEPTION 'profile_privileged_field_protected' USING ERRCODE = '42501',
    DETAIL = 'Role, account type, institution, regulator, status and email are changed only through the account administration functions.';
END $fn$;

DROP TRIGGER IF EXISTS trg_profiles_protect_privileged_columns ON public.profiles;
CREATE TRIGGER trg_profiles_protect_privileged_columns
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.trg_profiles_protect_privileged_columns();
