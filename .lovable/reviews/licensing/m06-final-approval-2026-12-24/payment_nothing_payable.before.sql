CREATE OR REPLACE FUNCTION public.payment_nothing_payable(_application_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app record;
  v_data jsonb;
  v_assessed numeric;
  v_has_assessment boolean := false;
  v_res jsonb;
  v_total numeric;
BEGIN
  SELECT id, data, request_kind INTO v_app FROM public.applications WHERE id = _application_id;
  IF v_app.id IS NULL THEN RETURN false; END IF;

  -- A fee record of this application decides: only a zero total means nothing is payable.
  -- (A paid-down balance is not "nothing payable"; that is decided by the payment rules.)
  SELECT true, fa.assessed_total INTO v_has_assessment, v_assessed
    FROM public.fee_assessments fa
   WHERE fa.application_id = _application_id AND fa.status <> 'VOID'
   ORDER BY fa.assessed_at DESC LIMIT 1;
  IF COALESCE(v_has_assessment, false) THEN
    RETURN COALESCE(v_assessed, 1) <= 0;
  END IF;

  -- No fee record: only an ordinary (non post-licence, non renewal) application may be
  -- treated as free, and only when the fee engine resolves nothing to pay.
  IF COALESCE(v_app.request_kind, 'INITIAL') = 'POST_LICENSE' THEN RETURN false; END IF;
  v_data := COALESCE(v_app.data, '{}'::jsonb);
  IF COALESCE(v_data->>'is_renewal','') = 'true'
     OR COALESCE(v_data->>'service_name','') = 'Renew'
     OR COALESCE(v_data->>'service','') = 'Renew' THEN
    RETURN false;
  END IF;
  IF NULLIF(btrim(COALESCE(v_data->>'sector_id','')),'') IS NULL THEN RETURN false; END IF;

  v_res := public.fee_assessment_resolve_lines(_application_id);
  IF COALESCE((v_res->>'found')::boolean, false) IS NOT TRUE THEN RETURN false; END IF;

  SELECT COALESCE(sum((x->>'amount')::numeric), 0) INTO v_total
    FROM jsonb_array_elements(COALESCE(v_res->'lines','[]'::jsonb)) x
   WHERE COALESCE((x->>'blocking')::boolean, true);
  RETURN v_total <= 0;
END $function$
;
