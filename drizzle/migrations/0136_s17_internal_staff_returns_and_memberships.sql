CREATE OR REPLACE FUNCTION public.returns_require(_action text) RETURNS void
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Authentication required' USING ERRCODE='42501'; END IF;
  IF public.is_super_admin(auth.uid()) THEN RETURN; END IF;
  IF public.sec_is_internal_user(auth.uid())
     AND public.has_permission(auth.uid(), 'returns_management', _action) THEN RETURN; END IF;
  RAISE EXCEPTION 'Not authorised for returns %', _action USING ERRCODE='42501';
END $$;
ALTER POLICY eum_read_own_or_internal ON public.entity_user_memberships
 USING (user_id = auth.uid() OR (public.sec_is_internal_user(auth.uid()) AND public.sec_has_permission(auth.uid(), 'entity_membership', 'view')));
ALTER POLICY eum_manage ON public.entity_user_memberships
 USING (public.sec_is_internal_user(auth.uid()) AND public.sec_has_permission(auth.uid(), 'entity_membership', 'manage') AND (user_id <> auth.uid() OR public.is_super_admin(auth.uid())))
 WITH CHECK (public.sec_is_internal_user(auth.uid()) AND public.sec_has_permission(auth.uid(), 'entity_membership', 'manage') AND (user_id <> auth.uid() OR public.is_super_admin(auth.uid())));