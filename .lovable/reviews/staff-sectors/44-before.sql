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
  END IF;
  PERFORM public.enforce_scoped_permission('prudential_supervision', _action, _entity_id, v_sector, NULL);
END; $function$
;
