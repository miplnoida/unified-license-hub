-- Changing or recalculating a financial group requires management authority AND supervisory scope over that group.
CREATE OR REPLACE FUNCTION public.can_manage_financial_group_in_scope(_user uuid, _group_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.can_manage_financial_group(_user)
     AND (
       public.can_read_financial_group(_user, _group_id)
       -- a group that has no holding entity and no member yet has no scope to test; its first set-up stays possible
       OR (NOT EXISTS (SELECT 1 FROM public.financial_group_members m WHERE m.group_id = _group_id)
           AND EXISTS (SELECT 1 FROM public.financial_groups g WHERE g.id = _group_id AND g.holding_entity_id IS NULL))
     );
$function$;
REVOKE ALL ON FUNCTION public.can_manage_financial_group_in_scope(uuid, uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.can_manage_financial_group_in_scope(uuid, uuid) TO authenticated, service_role;

DROP POLICY IF EXISTS fgm_write ON public.financial_group_members;
CREATE POLICY fgm_write ON public.financial_group_members FOR ALL TO authenticated
  USING (public.can_manage_financial_group_in_scope(auth.uid(), group_id))
  WITH CHECK (public.can_manage_financial_group_in_scope(auth.uid(), group_id));

DROP POLICY IF EXISTS ige_write ON public.intragroup_exposures;
CREATE POLICY ige_write ON public.intragroup_exposures FOR ALL TO authenticated
  USING (public.can_manage_financial_group_in_scope(auth.uid(), group_id))
  WITH CHECK (public.can_manage_financial_group_in_scope(auth.uid(), group_id));

DROP POLICY IF EXISTS gcm_write ON public.group_consolidation_methods;
CREATE POLICY gcm_write ON public.group_consolidation_methods FOR ALL TO authenticated
  USING (public.can_manage_financial_group_in_scope(auth.uid(), group_id))
  WITH CHECK (public.can_manage_financial_group_in_scope(auth.uid(), group_id));

DROP POLICY IF EXISTS fg_update ON public.financial_groups;
CREATE POLICY fg_update ON public.financial_groups FOR UPDATE TO authenticated
  USING (public.can_manage_financial_group_in_scope(auth.uid(), id))
  WITH CHECK (public.can_manage_financial_group(auth.uid()));

-- The recalculation command gets the same scope test, placed in front of the existing routine.
ALTER FUNCTION public.group_consolidated_recompute(uuid, text) RENAME TO group_consolidated_recompute_internal;
REVOKE ALL ON FUNCTION public.group_consolidated_recompute_internal(uuid, text) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.group_consolidated_recompute(_group_id uuid, _period_key text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF NOT public.can_manage_financial_group(auth.uid()) THEN
    RAISE EXCEPTION 'not authorised to recompute group consolidation' USING ERRCODE = '42501';
  END IF;
  IF EXISTS (SELECT 1 FROM public.financial_groups g WHERE g.id = _group_id)
     AND NOT public.can_manage_financial_group_in_scope(auth.uid(), _group_id) THEN
    RAISE EXCEPTION 'GROUP_OUT_OF_SCOPE: this financial group is outside your supervisory scope' USING ERRCODE = '42501';
  END IF;
  RETURN public.group_consolidated_recompute_internal(_group_id, _period_key);
END $function$;
REVOKE ALL ON FUNCTION public.group_consolidated_recompute(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.group_consolidated_recompute(uuid, text) TO authenticated, service_role;