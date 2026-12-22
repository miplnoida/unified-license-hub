-- 0254: recreate supervisory_signal_read without the wrapping (SELECT ...)
DROP POLICY IF EXISTS supervisory_signal_read ON public.supervisory_signal;
CREATE POLICY supervisory_signal_read ON public.supervisory_signal FOR SELECT TO authenticated
  USING (is_super_admin(auth.uid()) OR has_any_permission(auth.uid(), ARRAY['supervisory_spine.view','prudential_supervision.view','market_conduct.run_conduct_analytics','aml_supervision.view']));
-- 0255
DROP POLICY IF EXISTS ai_insights_executive_author_only ON public.ai_insights;
