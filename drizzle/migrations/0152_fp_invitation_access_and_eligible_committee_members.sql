-- One shared rule for declaration invitation access: Fit & Proper permission for the
-- action plus regulator coverage of the assessment (or the individual when no assessment).
CREATE OR REPLACE FUNCTION public.fp_invitation_access(_user uuid, _individual_id uuid, _assessment_id uuid, _action text)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $$
  SELECT _user IS NOT NULL AND (
    public.is_super_admin(_user)
    OR (
      public.fp_is_staff(_user)
      AND public.sec_has_permission(_user, 'fit_and_proper', CASE WHEN _action = 'view' THEN 'view' ELSE 'edit' END)
      AND CASE
            WHEN _assessment_id IS NOT NULL THEN public.fp_staff_covers_assessment(_user, _assessment_id)
            WHEN _individual_id IS NOT NULL THEN public.fp_staff_covers_individual(_user, _individual_id)
            ELSE false
          END
    )
  );
$$;
REVOKE ALL ON FUNCTION public.fp_invitation_access(uuid, uuid, uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fp_invitation_access(uuid, uuid, uuid, text) TO authenticated, service_role;

DROP POLICY IF EXISTS fp_staff_read_invitations ON public.declaration_invitations;
DROP POLICY IF EXISTS fp_staff_insert_invitations ON public.declaration_invitations;
DROP POLICY IF EXISTS fp_staff_update_invitations ON public.declaration_invitations;

CREATE POLICY fp_staff_read_invitations ON public.declaration_invitations
  FOR SELECT TO authenticated
  USING (public.fp_invitation_access(auth.uid(), individual_id, assessment_id, 'view'));

CREATE POLICY fp_staff_insert_invitations ON public.declaration_invitations
  FOR INSERT TO authenticated
  WITH CHECK (public.fp_invitation_access(auth.uid(), individual_id, assessment_id, 'edit'));

CREATE POLICY fp_staff_update_invitations ON public.declaration_invitations
  FOR UPDATE TO authenticated
  USING (public.fp_invitation_access(auth.uid(), individual_id, assessment_id, 'edit'))
  WITH CHECK (public.fp_invitation_access(auth.uid(), individual_id, assessment_id, 'edit'));

-- People who may be added to a committee: same tests fp_committee_member_add applies.
CREATE OR REPLACE FUNCTION public.fp_committee_eligible_members(_committee_id uuid)
RETURNS TABLE (id uuid, full_name text, email text)
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE _reg uuid; _found boolean;
BEGIN
  PERFORM public.enforce_permission('fit_and_proper_committee','edit');
  SELECT true, c.regulator_id INTO _found, _reg FROM public.fp_committees c WHERE c.id = _committee_id;
  IF NOT COALESCE(_found, false) OR NOT public.fp_committee_readable(auth.uid(), _committee_id) THEN
    RAISE EXCEPTION 'committee not found' USING ERRCODE='22023';
  END IF;
  RETURN QUERY
    SELECT p.id, p.full_name::text, p.email::text
      FROM public.profiles p
     WHERE COALESCE(p.status::text, 'active') = 'active'
       AND public.fp_is_staff(p.id)
       AND (_reg IS NULL OR public.fp_staff_covers(p.id, ARRAY[_reg], false))
       AND NOT EXISTS (SELECT 1 FROM public.fp_committee_members m
                        WHERE m.committee_id = _committee_id AND m.user_id = p.id AND m.is_active)
     ORDER BY p.full_name NULLS LAST, p.id;
END; $$;
REVOKE ALL ON FUNCTION public.fp_committee_eligible_members(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fp_committee_eligible_members(uuid) TO authenticated, service_role;