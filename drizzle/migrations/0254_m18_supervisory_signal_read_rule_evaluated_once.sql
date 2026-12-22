-- Same predicate as before; the scalar sub-select makes it an init plan (evaluated once per statement)
-- because it does not depend on the row. Rollback: recreate the policy without the wrapping (SELECT ...).
DROP POLICY IF EXISTS supervisory_signal_read ON public.supervisory_signal;
CREATE POLICY supervisory_signal_read ON public.supervisory_signal FOR SELECT TO authenticated
  USING ((SELECT public.is_super_admin(auth.uid())
              OR public.has_any_permission(auth.uid(), ARRAY['supervisory_spine.view'::text, 'prudential_supervision.view'::text, 'market_conduct.run_conduct_analytics'::text, 'aml_supervision.view'::text])));