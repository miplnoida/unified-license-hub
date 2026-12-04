ALTER POLICY prudential_thresholds_read ON public.prudential_thresholds
  USING (
    public.is_super_admin(auth.uid())
    OR public.is_internal_staff(auth.uid())
    OR EXISTS (
      SELECT 1 FROM public.returns_filed rf
       WHERE rf.return_configuration_id = prudential_thresholds.return_config_id
         AND public.can_read_return_filed(auth.uid(), rf.id)
    )
  );
-- Rollback (reopens the finding): ALTER POLICY prudential_thresholds_read ON public.prudential_thresholds USING (true);