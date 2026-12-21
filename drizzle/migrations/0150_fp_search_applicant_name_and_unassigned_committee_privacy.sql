CREATE OR REPLACE FUNCTION public.fp_committee_readable(_user uuid, _committee_id uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $$
  SELECT _user IS NOT NULL AND (
    public.is_super_admin(_user)
    OR (public.is_internal_staff(_user) AND EXISTS (
          SELECT 1 FROM public.fp_committees c
           WHERE c.id = _committee_id
             AND ( (c.regulator_id IS NOT NULL AND c.regulator_id = ANY(public.sec_user_regulators(_user)))
                OR (c.regulator_id IS NULL AND EXISTS (
                      SELECT 1 FROM public.fp_committee_members m
                       WHERE m.committee_id = c.id AND m.user_id = _user AND m.is_active)) ))));
$$;
REVOKE ALL ON FUNCTION public.fp_committee_readable(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fp_committee_readable(uuid, uuid) TO authenticated, service_role;

DROP POLICY IF EXISTS fp_committees_scoped_read ON public.fp_committees;
CREATE POLICY fp_committees_scoped_read ON public.fp_committees
  FOR SELECT TO authenticated
  USING (public.fp_committee_readable(auth.uid(), id));

DROP POLICY IF EXISTS fp_committee_members_scoped_read ON public.fp_committee_members;
CREATE POLICY fp_committee_members_scoped_read ON public.fp_committee_members
  FOR SELECT TO authenticated
  USING (public.fp_committee_readable(auth.uid(), committee_id));

DROP FUNCTION IF EXISTS public.fp_application_search(text, integer);
CREATE FUNCTION public.fp_application_search(_q text, _limit integer DEFAULT 10)
RETURNS TABLE(id uuid, application_number text, license_type text, status text, applicant_name text)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid(); _term text := btrim(COALESCE(_q,''));
BEGIN
  PERFORM public.enforce_permission('fit_and_proper_initiation','initiate_assessment');
  IF length(_term) < 2 THEN RETURN; END IF;
  _term := replace(replace(replace(_term, '\', '\\'), '%', '\%'), '_', '\_');
  RETURN QUERY
    SELECT a.id, a.application_number::text, a.license_type::text, a.status::text,
           COALESCE(NULLIF(btrim(p.entity_name), ''), NULLIF(btrim(p.full_name), ''))::text
      FROM public.applications a
      LEFT JOIN public.profiles p ON p.id = a.applicant_id
     WHERE (a.application_number ILIKE '%' || _term || '%'
            OR p.entity_name ILIKE '%' || _term || '%'
            OR p.full_name ILIKE '%' || _term || '%')
       AND public.fp_application_link_allowed(_uid, a.id)
     ORDER BY a.application_number
     LIMIT LEAST(GREATEST(COALESCE(_limit, 10), 1), 25);
END $function$;
REVOKE ALL ON FUNCTION public.fp_application_search(text, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fp_application_search(text, integer) TO authenticated, service_role;