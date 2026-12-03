CREATE OR REPLACE FUNCTION public.trg_second_factor_switch_off_guard() RETURNS trigger
LANGUAGE plpgsql SET search_path TO 'public' AS $$
BEGIN
  IF OLD.two_factor_enabled IS TRUE
     AND NEW.two_factor_enabled IS DISTINCT FROM OLD.two_factor_enabled
     AND NOT public.second_factor_satisfied() THEN
    RAISE EXCEPTION 'second_factor_required' USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER trg_profiles_second_factor_guard BEFORE UPDATE OF two_factor_enabled ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.trg_second_factor_switch_off_guard();
CREATE TRIGGER trg_pre_license_users_second_factor_guard BEFORE UPDATE OF two_factor_enabled ON public.pre_license_users
  FOR EACH ROW EXECUTE FUNCTION public.trg_second_factor_switch_off_guard();