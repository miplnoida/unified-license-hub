-- 0071 Licensing lifecycle: server-authoritative form requirements, RFI response
-- rights, one editability rule, duplicate-submission guard, dormant payment rules.

CREATE OR REPLACE FUNCTION public.application_applicant_can_edit(_application_id uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $fn$
  SELECT COALESCE((
    SELECT CASE
      WHEN lower(COALESCE(a.status,'draft')) IN ('draft','in_progress','pending_payment')
        THEN a.submitted_at IS NULL
      WHEN lower(a.status) IN ('info_requested','query_raised','returned','returned_for_correction',
                               'resubmission_requested','resubmission_required')
        THEN true
      ELSE false
    END
    FROM public.applications a WHERE a.id = _application_id), false)
$fn$;
REVOKE ALL ON FUNCTION public.application_applicant_can_edit(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.application_applicant_can_edit(uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.application_can_respond_rfi(_user uuid, _application_id uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $fn$
  SELECT _user IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.applications a
     WHERE a.id = _application_id
       AND (a.applicant_id = _user
            OR public.external_can_access_application(_user, a.id, 'can_respond_rfi'::text)))
$fn$;
REVOKE ALL ON FUNCTION public.application_can_respond_rfi(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.application_can_respond_rfi(uuid, uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.can_mutate_application(_user uuid, _application_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT CASE
    WHEN _user IS NULL OR _application_id IS NULL THEN false
    WHEN public.is_super_admin(_user) THEN true
    WHEN public.has_permission(_user, 'application_management','edit') THEN true
    WHEN public.has_permission(_user, 'application_management','workflow_action') THEN true
    ELSE EXISTS (
      SELECT 1 FROM public.applications a
       WHERE a.id = _application_id
         -- Applicant side: only while unsubmitted or a correction is outstanding.
         AND public.application_applicant_can_edit(a.id)
         AND (
           a.applicant_id = _user
           OR public.external_can_access_application(_user, a.id, 'can_submit'::text)
           OR public.external_can_access_application(_user, a.id, 'can_respond_rfi'::text)
         )
    )
  END
$function$;
