-- Finance sees who a payment is from without opening the application, and the portal rule no longer opens
-- approved applications to staff who hold no application right (it answered yes for every member of staff).
CREATE OR REPLACE FUNCTION public.can_read_application(_user uuid, _application_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.application_within_responsibility(_user,_application_id) AND CASE
    WHEN _user IS NULL OR _application_id IS NULL THEN false
    WHEN public.is_super_admin(_user) THEN true
    WHEN public.has_permission(_user, 'application_management','view_all_entities') THEN true
    ELSE EXISTS (
      SELECT 1 FROM public.applications a
       WHERE a.id = _application_id
         AND (
           a.applicant_id = _user
           OR (public.has_permission(_user, 'application_management','view')
               AND NOT public.has_external_role(_user))
           OR (public.user_licensee_id(_user) IS NOT NULL
               AND a.id IN (SELECT public.application_ids_for_licensee(public.user_licensee_id(_user))))
           OR a.applicant_id IN (
             SELECT p.id FROM public.profiles p
              WHERE p.licensee_id IN (SELECT public.ppoc_mapped_licensee_ids(_user))
           )
           OR (public.has_external_role(_user) AND public.external_can_access_application(_user, a.id, 'can_view'::text))
         )
    )
  END
$function$;

CREATE FUNCTION public.payment_application_labels(_payment_ids uuid[]) RETURNS TABLE(payment_id uuid,application_number text,license_type text,applicant_name text)
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT p.id,a.application_number,a.license_type,
        COALESCE(NULLIF(btrim(u.full_name),''),NULLIF(btrim(f.full_name),''),NULLIF(btrim(a.data->>'applicant_name'),''))
   FROM public.payments p JOIN public.applications a ON a.id=p.application_id
   LEFT JOIN public.pre_license_users u ON u.id=a.applicant_id LEFT JOIN public.profiles f ON f.id=a.applicant_id
  WHERE p.id=ANY(_payment_ids[1:1000]) AND (public.is_super_admin(auth.uid()) OR public.payment_finance_can_read(auth.uid(),p.id)) $f$;
COMMENT ON FUNCTION public.payment_application_labels(uuid[]) IS 'Application number, licence type and applicant name for payments the caller may verify; nothing else from the application.';
REVOKE EXECUTE ON FUNCTION public.payment_application_labels(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.payment_application_labels(uuid[]) TO authenticated, service_role;
