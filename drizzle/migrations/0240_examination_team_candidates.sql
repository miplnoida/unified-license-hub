-- Staff who may be added to an examination team: the same rule the team guard enforces (active internal staff responsible for the institution).
CREATE OR REPLACE FUNCTION public.examination_team_candidates(_examination_id uuid)
RETURNS TABLE(user_id uuid, full_name text) LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT p.id, COALESCE(p.full_name, p.email)
    FROM public.examinations e
    JOIN public.profiles p ON p.status = 'active'
                          AND public.is_internal_staff(p.id)
                          AND NOT public.is_super_admin(p.id)
                          AND public.user_has_entity_assignment(p.id, e.entity_id)
   WHERE e.id = _examination_id
     AND public.can_read_examination_in_domain(auth.uid(), e.entity_id, e.domain_code)
   ORDER BY 2;
$$;
REVOKE ALL ON FUNCTION public.examination_team_candidates(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.examination_team_candidates(uuid) TO authenticated, service_role;
