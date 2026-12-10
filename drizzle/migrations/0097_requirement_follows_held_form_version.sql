-- 0097: a required-form entry follows the form version the application holds.
-- Rollback: .lovable/reviews/forms/rollback-0097.sql
CREATE OR REPLACE FUNCTION public.application_form_requirement_follow_held_version()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  UPDATE public.application_form_requirements r
     SET form_version_id = NEW.version_id, updated_at = now()
   WHERE r.application_id = NEW.application_id
     AND r.template_id = NEW.template_id
     AND r.form_version_id IS DISTINCT FROM NEW.version_id
     AND lower(COALESCE(r.status,'pending')) NOT IN ('complete','completed','submitted','approved','waived');
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.application_form_requirement_follow_held_version() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_application_form_versions_align_requirement ON public.application_form_versions;
CREATE TRIGGER trg_application_form_versions_align_requirement
AFTER INSERT OR UPDATE OF status, version_id ON public.application_form_versions
FOR EACH ROW WHEN (NEW.status = 'active')
EXECUTE FUNCTION public.application_form_requirement_follow_held_version();