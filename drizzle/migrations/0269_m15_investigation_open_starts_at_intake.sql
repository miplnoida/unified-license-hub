CREATE OR REPLACE FUNCTION public.conduct_investigation_open(_payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _id uuid; _after jsonb;
BEGIN
  _uid := public.conduct_require('market_conduct','initiate_investigation');
  IF coalesce(length(btrim(_payload->>'allegation')),0) < 10 THEN
    RAISE EXCEPTION 'Allegation summary required (min 10 characters)' USING ERRCODE = '22023';
  END IF;
  INSERT INTO public.conduct_investigations (
    source_type, source_id, licensee_id, product_id, allegation, priority, severity,
    assigned_investigator, status, due_date, scope, legal_basis, investigation_plan,
    metadata, opened_by
  ) VALUES (
    coalesce(_payload->>'source_type','manual'),
    nullif(_payload->>'source_id','')::uuid,
    nullif(_payload->>'licensee_id','')::uuid,
    nullif(_payload->>'product_id','')::uuid,
    btrim(_payload->>'allegation'),
    nullif(_payload->>'priority',''),
    nullif(_payload->>'severity',''),
    nullif(_payload->>'assigned_investigator','')::uuid,
    -- a new investigation always starts at intake ('opened'), the state every later step expects
    'opened',
    nullif(_payload->>'due_date','')::date,
    nullif(_payload->>'scope',''),
    nullif(_payload->>'legal_basis',''),
    nullif(_payload->>'investigation_plan',''),
    coalesce(_payload->'metadata','{}'::jsonb),
    _uid
  ) RETURNING id INTO _id;
  SELECT to_jsonb(i) INTO _after FROM public.conduct_investigations i WHERE i.id=_id;
  PERFORM public.log_compliance_audit('CREATE','conduct_investigation',_id,NULL,_after,NULL);
  RETURN _after;
END; $function$

;

-- Existing investigations saved with the unrecognised 'open' state are NOT changed here (owner decision 2026-12-22):
-- see .lovable/reviews/m14-m15-2026-12-22/investigation-open-status-correction-plan.md for the separate correction plan.
-- (removed) UPDATE public.conduct_investigations SET status = 'opened' WHERE status = 'open';
