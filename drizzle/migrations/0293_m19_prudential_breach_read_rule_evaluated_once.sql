-- The caller's prudential institution scope, computed once per statement.
-- Same sources as can_read_prudential_entity: supervision assignments for the prudential
-- function (or unmigrated rows), the legacy officer fields on the institution, and current entity links.
CREATE OR REPLACE FUNCTION public.prudential_scope_entity_ids()
 RETURNS SETOF uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH me AS (SELECT auth.uid() AS uid, public.regulatory_function_for_module('prudential_supervision') AS fn)
  SELECT a.entity_id
    FROM public.entity_supervision_assignments a, me
   WHERE me.uid IS NOT NULL
     AND a.status = 'active'
     AND a.effective_from <= now()
     AND (a.effective_to IS NULL OR a.effective_to > now())
     AND (a.lead_supervisor_user_id = me.uid OR a.alternate_supervisor_user_id = me.uid OR a.supervisor_id = me.uid)
     AND (me.fn IS NULL OR a.regulatory_function_id IS NULL OR a.regulatory_function_id = me.fn)
  UNION
  SELECT l.id
    FROM public.licensees l, me
   WHERE me.uid IS NOT NULL
     AND (l.lead_regulator_id = me.uid OR l.regulator_officer_id = me.uid OR l.alternate_regulator_id = me.uid)
  UNION
  SELECT eua.entity_id
    FROM public.entity_user_access eua, me
   WHERE eua.user_id = me.uid
     AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date);
$function$;
REVOKE EXECUTE ON FUNCTION public.prudential_scope_entity_ids() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.prudential_scope_entity_ids() TO authenticated, service_role;

DROP POLICY IF EXISTS return_threshold_breaches_read_canonical ON public.return_threshold_breaches;
CREATE POLICY return_threshold_breaches_read_canonical ON public.return_threshold_breaches
  FOR SELECT TO authenticated
  USING (
    (SELECT public.is_super_admin(auth.uid())
         OR public.has_permission(auth.uid(), 'prudential_supervision', 'view_all_entities'))
    OR ((SELECT public.has_permission(auth.uid(), 'prudential_supervision', 'view'))
        AND (entity_id IS NULL OR entity_id IN (SELECT public.prudential_scope_entity_ids())))
  );

DROP POLICY IF EXISTS "detection runs readable by supervisors" ON public.prudential_detection_runs;
CREATE POLICY "detection runs readable by supervisors" ON public.prudential_detection_runs
  FOR SELECT TO authenticated
  USING (
    (SELECT public.is_super_admin(auth.uid())
         OR public.has_permission(auth.uid(), 'prudential_supervision', 'view_all_entities'))
    OR ((SELECT public.has_permission(auth.uid(), 'prudential_supervision', 'view'))
        AND (entity_id IS NULL OR entity_id IN (SELECT public.prudential_scope_entity_ids())))
  );

DROP POLICY IF EXISTS "Prudential readers can view breach acknowledgements" ON public.return_threshold_breach_acknowledgements;
CREATE POLICY "Prudential readers can view breach acknowledgements" ON public.return_threshold_breach_acknowledgements
  FOR SELECT TO authenticated
  USING (
    (SELECT public.is_super_admin(auth.uid())
         OR public.has_permission(auth.uid(), 'prudential_supervision', 'view_all_entities'))
    OR ((SELECT public.has_permission(auth.uid(), 'prudential_supervision', 'view'))
        AND (entity_id IS NULL OR entity_id IN (SELECT public.prudential_scope_entity_ids())))
  );