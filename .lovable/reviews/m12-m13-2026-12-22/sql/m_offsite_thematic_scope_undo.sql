-- Undo for 0226 (off-site review information, open corrective action count, thematic review regulator scope). Draft reference only.
DROP FUNCTION IF EXISTS public.examination_review_information(uuid);
DROP FUNCTION IF EXISTS public.examination_open_corrective_action_count(uuid);
DROP TRIGGER IF EXISTS trg_thematic_scope_guard ON public.thematic_reviews;
DROP POLICY IF EXISTS thematic_scope_read ON public.thematic_reviews;
DROP TRIGGER IF EXISTS trg_thematic_scope_guard ON public.thematic_review_actions;
DROP POLICY IF EXISTS thematic_scope_read ON public.thematic_review_actions;
DROP TRIGGER IF EXISTS trg_thematic_scope_guard ON public.thematic_review_entities;
DROP POLICY IF EXISTS thematic_scope_read ON public.thematic_review_entities;
DROP TRIGGER IF EXISTS trg_thematic_scope_guard ON public.thematic_review_evidence;
DROP POLICY IF EXISTS thematic_scope_read ON public.thematic_review_evidence;
DROP TRIGGER IF EXISTS trg_thematic_scope_guard ON public.thematic_review_findings;
DROP POLICY IF EXISTS thematic_scope_read ON public.thematic_review_findings;
DROP TRIGGER IF EXISTS trg_thematic_scope_guard ON public.thematic_review_letters;
DROP POLICY IF EXISTS thematic_scope_read ON public.thematic_review_letters;
DROP TRIGGER IF EXISTS trg_thematic_scope_guard ON public.thematic_review_products;
DROP POLICY IF EXISTS thematic_scope_read ON public.thematic_review_products;
DROP TRIGGER IF EXISTS trg_thematic_scope_guard ON public.thematic_review_reports;
DROP POLICY IF EXISTS thematic_scope_read ON public.thematic_review_reports;
DROP TRIGGER IF EXISTS trg_thematic_scope_guard ON public.thematic_review_status_history;
DROP POLICY IF EXISTS thematic_scope_read ON public.thematic_review_status_history;
DROP FUNCTION IF EXISTS public.thematic_review_scope_guard();
CREATE OR REPLACE FUNCTION public.can_manage_thematic_review(_review_id uuid DEFAULT NULL::uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT public.is_trusted_service_request()
      OR public.is_super_admin(auth.uid())
      OR (
        NOT public.has_external_role(auth.uid())
        AND public.has_permission(auth.uid(), 'market_conduct', 'initiate_thematic_review')
      )
$$;
DROP FUNCTION IF EXISTS public.thematic_review_in_scope(uuid, uuid);
