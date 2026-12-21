-- DEF-E3-92: a licence issued from an application recorded the applying account
-- as holder, while every post-licence rule resolves the institution from
-- licenses.holder_id. Renewal and post-licence requests were therefore refused.
-- From issuance onwards the institution linked to the licence is its holder.
-- Scope is deliberately narrow: only on the issuance link, only when the current
-- holder is the applicant of the originating application, never when the holder
-- is already an institution.
CREATE OR REPLACE FUNCTION public.tg_entity_licenses_holder_is_institution()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.source IS DISTINCT FROM 'LICENCE_ISSUANCE' THEN
    RETURN NEW;
  END IF;

  UPDATE public.licenses l
     SET holder_id = NEW.entity_id,
         updated_at = now()
   WHERE l.id = NEW.license_id
     AND l.holder_id IS DISTINCT FROM NEW.entity_id
     AND NOT EXISTS (SELECT 1 FROM public.licensees h WHERE h.id = l.holder_id)
     AND EXISTS (SELECT 1 FROM public.applications a
                  WHERE a.id = l.application_id AND a.applicant_id = l.holder_id);

  RETURN NEW;
END $function$;

REVOKE ALL ON FUNCTION public.tg_entity_licenses_holder_is_institution() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_entity_licenses_holder_is_institution ON public.entity_licenses;
CREATE TRIGGER trg_entity_licenses_holder_is_institution
  AFTER INSERT ON public.entity_licenses
  FOR EACH ROW EXECUTE FUNCTION public.tg_entity_licenses_holder_is_institution();