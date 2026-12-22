CREATE OR REPLACE FUNCTION public.conduct_finding_raise(_payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid;
  _src_type text := nullif(btrim(_payload->>'source_type'), '');
  _src_id uuid := nullif(_payload->>'source_id', '')::uuid;
  _inv uuid; _cmp uuid; _entity uuid; _id uuid;
BEGIN
  _uid := public.conduct_require('market_conduct', 'edit');
  IF _src_type IS NULL OR _src_id IS NULL THEN
    RAISE EXCEPTION 'A finding must record its exact source (source_type and source_id)' USING ERRCODE = '22023';
  END IF;
  IF coalesce(length(btrim(_payload->>'title')), 0) < 5 THEN
    RAISE EXCEPTION 'A finding title of at least 5 characters is required' USING ERRCODE = '22023';
  END IF;

  IF _src_type = 'conduct_investigation' THEN
    SELECT i.id, i.licensee_id,
           CASE WHEN i.source_type = 'complaint' THEN i.source_id ELSE NULL END
      INTO _inv, _entity, _cmp
      FROM public.conduct_investigations i WHERE i.id = _src_id;
    IF _inv IS NULL THEN RAISE EXCEPTION 'Source investigation not found' USING ERRCODE = 'P0002'; END IF;
  ELSIF _src_type = 'complaint' THEN
    SELECT c.id, coalesce(c.licensee_id, c.license_holder_id) INTO _cmp, _entity
      FROM public.complaints c WHERE c.id = _src_id;
    IF _cmp IS NULL THEN RAISE EXCEPTION 'Source complaint not found' USING ERRCODE = 'P0002'; END IF;
  ELSIF _src_type = 'conduct_alert' THEN
    SELECT a.licensee_id, a.complaint_id, a.investigation_id INTO _entity, _cmp, _inv
      FROM public.conduct_alerts a WHERE a.id = _src_id;
  END IF;

  _entity := coalesce(nullif(_payload->>'entity_id','')::uuid, _entity);

  -- The same conclusion is recorded once per source case.
  IF EXISTS (SELECT 1 FROM public.conduct_findings f
              WHERE f.source_type = _src_type AND f.source_id = _src_id
                AND f.status <> 'dismissed'
                AND lower(btrim(f.title)) = lower(btrim(_payload->>'title'))) THEN
    RAISE EXCEPTION 'duplicate_finding: a finding with this title has already been raised from this case' USING ERRCODE = '23505';
  END IF;

  INSERT INTO public.conduct_findings(
    finding_reference, source_type, source_id, investigation_id, complaint_id, entity_id,
    category, conduct_risk_category_id, title, description, severity, legal_basis,
    status, owner_id, owner_team, created_by)
  VALUES (
    public.conduct_finding_next_reference(), _src_type, _src_id, _inv, _cmp, _entity,
    nullif(btrim(_payload->>'category'), ''),
    nullif(_payload->>'conduct_risk_category_id','')::uuid,
    btrim(_payload->>'title'),
    nullif(btrim(_payload->>'description'), ''),
    coalesce(nullif(_payload->>'severity',''), 'medium'),
    nullif(btrim(_payload->>'legal_basis'), ''),
    CASE WHEN coalesce(btrim(_payload->>'description'),'') = '' THEN 'draft' ELSE 'under_analysis' END,
    coalesce(nullif(_payload->>'owner_id','')::uuid, _uid),
    nullif(btrim(_payload->>'owner_team'), ''),
    _uid)
  RETURNING id INTO _id;

  PERFORM public.log_compliance_audit('CREATE', 'conduct_finding', _id, NULL,
    (SELECT to_jsonb(f) FROM public.conduct_findings f WHERE f.id = _id),
    'Finding raised from ' || _src_type);

  RETURN jsonb_build_object('id', _id);
END; $function$

;
