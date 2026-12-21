CREATE OR REPLACE FUNCTION public.organization_legal_name_display_projection()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.legal_name IS DISTINCT FROM OLD.legal_name
     AND (OLD.display_name IS NULL OR OLD.display_name = OLD.legal_name) THEN
    NEW.display_name := NEW.legal_name;
    UPDATE public.parties
       SET display_name = NEW.legal_name
     WHERE id = NEW.party_id
       AND (display_name IS NULL OR display_name = OLD.legal_name);
  END IF;
  RETURN NEW;
END $function$;

DROP TRIGGER IF EXISTS trg_organization_legal_name_display_projection ON public.organizations;
CREATE TRIGGER trg_organization_legal_name_display_projection
  BEFORE UPDATE OF legal_name ON public.organizations
  FOR EACH ROW EXECUTE FUNCTION public.organization_legal_name_display_projection();

UPDATE public.organizations
   SET display_name = legal_name
 WHERE party_id = 'c8534d0a-f00e-47c8-8f90-54fac3696a9f'
   AND legal_name = 'QA-E3 Registration Applicant Limited'
   AND display_name = 'QA-E3 Registration Applicant Ltd';

UPDATE public.parties
   SET display_name = 'QA-E3 Registration Applicant Limited'
 WHERE id = 'c8534d0a-f00e-47c8-8f90-54fac3696a9f'
   AND display_name = 'QA-E3 Registration Applicant Ltd';