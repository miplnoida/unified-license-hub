-- Classification impact: fixed look-ups only (no EXECUTE, no catalogue-driven identifiers).
-- Table/column pairs are exactly those the previous version resolved on 3 Dec 2026.
CREATE OR REPLACE FUNCTION public.classification_dependency_impact(_entity_type text, _entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_out jsonb := '{}'::jsonb;
BEGIN
  IF auth.uid() IS NOT NULL AND NOT (public.is_super_admin(auth.uid())
       OR public.has_permission(auth.uid(), 'settings', 'view')
       OR public.has_permission(auth.uid(), 'settings', 'edit')) THEN
    RAISE EXCEPTION 'not authorised' USING ERRCODE = '42501';
  END IF;
  IF _entity_type IS NULL OR _entity_type NOT IN ('sector','sub_sector','business_type','scheme','class') THEN
    RETURN jsonb_build_object('supported', false);
  END IF;

  IF _entity_type = 'sector' THEN
    SELECT COALESCE(jsonb_object_agg(x.t, x.n), '{}'::jsonb) INTO v_out FROM (
      SELECT 'classification_business_types'::text AS t, count(*) AS n FROM public.classification_business_types WHERE sector_id = _entity_id
      UNION ALL SELECT 'fee_configurations', count(*) FROM public.fee_configurations WHERE sector_id = _entity_id
      UNION ALL SELECT 'form_templates', count(*) FROM public.form_templates WHERE sector_id = _entity_id
      UNION ALL SELECT 'licensees', count(*) FROM public.licensees WHERE sector_id = _entity_id
      UNION ALL SELECT 'licenses', count(*) FROM public.licenses WHERE sector_id = _entity_id
      UNION ALL SELECT 'return_configs', count(*) FROM public.return_configs WHERE sector_id = _entity_id
      UNION ALL SELECT 'return_configurations', count(*) FROM public.return_configurations WHERE sector_id = _entity_id
      UNION ALL SELECT 'sub_sectors', count(*) FROM public.sub_sectors WHERE sector_id = _entity_id
    ) x WHERE x.n > 0;
  ELSIF _entity_type = 'sub_sector' THEN
    SELECT COALESCE(jsonb_object_agg(x.t, x.n), '{}'::jsonb) INTO v_out FROM (
      SELECT 'classification_business_types'::text AS t, count(*) AS n FROM public.classification_business_types WHERE sub_sector_id = _entity_id
      UNION ALL SELECT 'fee_configurations', count(*) FROM public.fee_configurations WHERE sub_sector_id = _entity_id
      UNION ALL SELECT 'form_templates', count(*) FROM public.form_templates WHERE sub_sector_id = _entity_id
      UNION ALL SELECT 'licensees', count(*) FROM public.licensees WHERE sub_sector_id = _entity_id
      UNION ALL SELECT 'licenses', count(*) FROM public.licenses WHERE sub_sector_id = _entity_id
      UNION ALL SELECT 'return_configurations', count(*) FROM public.return_configurations WHERE sub_sector_id = _entity_id
    ) x WHERE x.n > 0;
  ELSIF _entity_type = 'business_type' THEN
    SELECT COALESCE(jsonb_object_agg(x.t, x.n), '{}'::jsonb) INTO v_out FROM (
      SELECT 'authorization_schemes'::text AS t, count(*) AS n FROM public.authorization_schemes WHERE business_type_id = _entity_id
    ) x WHERE x.n > 0;
  END IF;
  -- 'scheme' and 'class': no referencing table carries those columns today; result is an empty set, as before.

  RETURN jsonb_build_object(
    'supported', true,
    'entity_type', _entity_type,
    'entity_id', _entity_id,
    'references', v_out,
    'total_references', (SELECT coalesce(sum(value::bigint),0) FROM jsonb_each_text(v_out))
  );
END $function$;

-- Self-test: no dynamic command remains, and counts match a direct count for a sector in use.
DO $test$
DECLARE
  v_src text;
  v_sector uuid;
  v_expected bigint;
  v_got bigint;
BEGIN
  SELECT prosrc INTO v_src FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
   WHERE n.nspname = 'public' AND p.proname = 'classification_dependency_impact';
  IF v_src ~* '\mexecute\M' OR v_src ~* 'format\s*\(' THEN
    RAISE EXCEPTION 'classification self-test failed: dynamic command still present';
  END IF;
  SELECT sector_id INTO v_sector FROM public.licensees WHERE sector_id IS NOT NULL LIMIT 1;
  IF v_sector IS NOT NULL THEN
    SELECT count(*) INTO v_expected FROM public.licensees WHERE sector_id = v_sector;
    v_got := (public.classification_dependency_impact('sector', v_sector) -> 'references' ->> 'licensees')::bigint;
    IF v_got IS DISTINCT FROM v_expected THEN
      RAISE EXCEPTION 'classification self-test failed: licensees % vs %', v_got, v_expected;
    END IF;
  END IF;
  IF (public.classification_dependency_impact('nonsense', gen_random_uuid()) ->> 'supported')::boolean THEN
    RAISE EXCEPTION 'classification self-test failed: unknown type accepted';
  END IF;
END
$test$;