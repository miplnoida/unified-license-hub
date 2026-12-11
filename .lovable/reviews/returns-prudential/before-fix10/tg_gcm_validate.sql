CREATE OR REPLACE FUNCTION public.tg_gcm_validate()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE r jsonb; t text;
BEGIN
  IF jsonb_typeof(COALESCE(NEW.ratio_rules, '[]'::jsonb)) <> 'array' THEN
    RAISE EXCEPTION 'METHODOLOGY_RULES_NOT_ARRAY: ratio rules must be a list' USING ERRCODE = '22023';
  END IF;

  FOR r IN SELECT x FROM jsonb_array_elements(COALESCE(NEW.ratio_rules, '[]'::jsonb)) x LOOP
    IF jsonb_typeof(r) <> 'object' THEN
      RAISE EXCEPTION 'METHODOLOGY_RULE_NOT_OBJECT: each ratio rule must be an object' USING ERRCODE = '22023';
    END IF;
    IF COALESCE(btrim(r->>'ratio_key'), '') = '' THEN
      RAISE EXCEPTION 'METHODOLOGY_RULE_RATIO_KEY_REQUIRED: each ratio rule requires a ratio key' USING ERRCODE = '22023';
    END IF;
    IF COALESCE(r->>'method', 'sum') NOT IN ('sum', 'weighted_avg') THEN
      RAISE EXCEPTION 'METHODOLOGY_RULE_METHOD_UNSUPPORTED: aggregation method % is not supported by the consolidation engine (use sum or weighted_avg)', r->>'method'
        USING ERRCODE = '22023';
    END IF;
    IF r ? 'eliminate' AND jsonb_typeof(r->'eliminate') <> 'boolean' THEN
      RAISE EXCEPTION 'METHODOLOGY_RULE_ELIMINATE_INVALID: eliminate must be true or false' USING ERRCODE = '22023';
    END IF;
  END LOOP;

  FOREACH t IN ARRAY COALESCE(NEW.eliminate_exposure_types, ARRAY[]::text[]) LOOP
    IF t NOT IN ('loan', 'deposit', 'capital', 'guarantee', 'other') THEN
      RAISE EXCEPTION 'METHODOLOGY_EXPOSURE_TYPE_INVALID: % is not a supported exposure type', t
        USING ERRCODE = '22023';
    END IF;
  END LOOP;

  IF NEW.large_exposure_pct IS NULL OR NEW.large_exposure_pct < 0 OR NEW.large_exposure_pct > 100 THEN
    RAISE EXCEPTION 'METHODOLOGY_LARGE_EXPOSURE_PCT_INVALID: the large exposure threshold must be between 0 and 100'
      USING ERRCODE = '22023';
  END IF;

  RETURN NEW;
END; $function$
;
