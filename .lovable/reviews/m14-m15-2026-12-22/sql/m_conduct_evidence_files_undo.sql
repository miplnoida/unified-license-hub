CREATE OR REPLACE FUNCTION public.fp_can_read_evidence_object(_user uuid, _name text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_individual uuid;
  v_registered boolean;
BEGIN
  SELECT individual_id, true INTO v_individual, v_registered
  FROM public.fp_condition_evidence
  WHERE file_path = _name
  LIMIT 1;

  IF coalesce(v_registered,false) THEN
    -- condition evidence: individual-scoped, never "any F&P viewer"
    RETURN v_individual IS NULL
             AND public.has_permission(_user,'fit_and_proper','view')
           OR public.can_read_fp_individual(_user, v_individual);
  END IF;

  -- every other object in the bucket keeps the previous module-level rule
  RETURN public.is_super_admin(_user)
      OR public.has_permission(_user,'fit_and_proper','view');
END;
$function$

;
DROP POLICY IF EXISTS conduct_evidence_file_write ON storage.objects;
