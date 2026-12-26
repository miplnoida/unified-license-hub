-- Prudential actions on an institution follow the officer's current prudential responsibilities (regulator and sector), as plans and examinations do.
CREATE OR REPLACE FUNCTION public.prudential_enforce(_action text, _entity_id uuid DEFAULT NULL::uuid)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_sector uuid;
BEGIN
  IF _entity_id IS NOT NULL THEN
    SELECT sector_id INTO v_sector FROM public.licensees WHERE id = _entity_id;
    IF auth.uid() IS NOT NULL AND NOT public.is_super_admin(auth.uid()) AND public.is_internal_staff(auth.uid())
       AND NOT public.supervision_entity_in_scope(auth.uid(), _entity_id, 'PRUDENTIAL') THEN
      RAISE EXCEPTION 'permission denied: this institution is outside your prudential responsibilities' USING ERRCODE = '42501';
    END IF;
  END IF;
  PERFORM public.enforce_scoped_permission('prudential_supervision', _action, _entity_id, v_sector, NULL);
END; $function$
;
