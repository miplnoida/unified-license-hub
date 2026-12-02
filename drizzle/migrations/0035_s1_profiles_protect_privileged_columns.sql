CREATE OR REPLACE FUNCTION public.trg_profiles_protect_privileged_columns()
RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public' AS $fn$
DECLARE uid uuid := auth.uid();
BEGIN
  -- Server commands and backend functions run as their owner / service role and are not narrowed here.
  IF current_user NOT IN ('authenticated', 'anon') THEN RETURN NEW; END IF;

  IF TG_OP = 'UPDATE'
     AND NEW.id IS NOT DISTINCT FROM OLD.id
     AND NEW.role IS NOT DISTINCT FROM OLD.role
     AND NEW.user_type IS NOT DISTINCT FROM OLD.user_type
     AND NEW.licensee_id IS NOT DISTINCT FROM OLD.licensee_id
     AND NEW.role_id IS NOT DISTINCT FROM OLD.role_id
     AND NEW.status IS NOT DISTINCT FROM OLD.status
     AND NEW.email IS NOT DISTINCT FROM OLD.email
     AND NEW.regulator_id IS NOT DISTINCT FROM OLD.regulator_id
     AND NEW.force_password_change IS NOT DISTINCT FROM OLD.force_password_change THEN
    RETURN NEW;
  END IF;

  IF uid IS NOT NULL AND public.is_super_admin(uid) THEN RETURN NEW; END IF;

  RAISE EXCEPTION 'profile_privileged_field_protected' USING ERRCODE = '42501',
    DETAIL = 'Role, account type, institution, regulator, status, email and the password-change requirement are changed only through the account administration functions.';
END $fn$;

DROP TRIGGER IF EXISTS trg_profiles_protect_privileged_columns ON public.profiles;
CREATE TRIGGER trg_profiles_protect_privileged_columns
  BEFORE INSERT OR UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.trg_profiles_protect_privileged_columns();