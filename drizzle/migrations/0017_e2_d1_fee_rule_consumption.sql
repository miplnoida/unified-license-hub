CREATE OR REPLACE FUNCTION public.fee_rule_condition_met(_cond jsonb, _data jsonb)
 RETURNS boolean
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
DECLARE
  f text := NULLIF(btrim(COALESCE(_cond->>'field','')),'');
  op text := lower(COALESCE(_cond->>'operator','eq'));
  want text := btrim(COALESCE(_cond->>'value',''));
  have text;
  hn numeric; wn numeric;
BEGIN
  IF f IS NULL THEN RETURN true; END IF;
  have := btrim(COALESCE(_data->>f, ''));
  IF have = '' THEN RETURN false; END IF;
  IF op = 'eq' THEN
    IF have ~ '^-?[0-9]+(\.[0-9]+)?$' AND want ~ '^-?[0-9]+(\.[0-9]+)?$' THEN
      RETURN have::numeric = want::numeric;
    END IF;
    RETURN lower(have) = lower(want);
  END IF;
  IF have !~ '^-?[0-9]+(\.[0-9]+)?$' OR want !~ '^-?[0-9]+(\.[0-9]+)?$' THEN RETURN false; END IF;
  hn := have::numeric; wn := want::numeric;
  RETURN CASE op WHEN 'gte' THEN hn >= wn WHEN 'lte' THEN hn <= wn
                 WHEN 'gt' THEN hn > wn WHEN 'lt' THEN hn < wn ELSE false END;
END $function$;

CREATE OR REPLACE FUNCTION public.fee_line_apply_rules(_line jsonb, _data jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_cfg uuid := NULLIF(_line->>'fee_configuration_id','')::uuid;
  v_base numeric := COALESCE((_line->>'amount')::numeric, 0);
  v_amt numeric := v_base;
  v_next numeric;
  v_applied jsonb := '[]'::jsonb;
  r record;
BEGIN
  IF v_cfg IS NULL THEN RETURN _line; END IF;
  FOR r IN SELECT * FROM public.fee_rules
            WHERE fee_configuration_id = v_cfg AND is_active
              AND rule_type IN ('discount','exemption')
            ORDER BY priority ASC, created_at ASC, id LOOP
    CONTINUE WHEN NOT public.fee_rule_condition_met(COALESCE(r.condition,'{}'::jsonb), _data);
    IF r.rule_type = 'exemption' THEN
      v_applied := v_applied || jsonb_build_object('rule_id', r.id, 'name', r.name, 'type', 'exemption', 'reduction', v_amt);
      v_amt := 0;
      EXIT;
    END IF;
    v_next := GREATEST(0, ROUND(v_amt * (1 - COALESCE(r.discount_percent,0)/100.0) - COALESCE(r.discount_amount,0), 2));
    v_applied := v_applied || jsonb_build_object('rule_id', r.id, 'name', r.name, 'type', 'discount', 'reduction', v_amt - v_next);
    v_amt := v_next;
  END LOOP;
  IF jsonb_array_length(v_applied) = 0 THEN RETURN _line; END IF;
  RETURN _line || jsonb_build_object('amount', v_amt, 'unit_amount', v_amt,
                                     'base_amount', ROUND(v_base,2), 'applied_rules', v_applied);
END $function$;

REVOKE EXECUTE ON FUNCTION public.fee_line_apply_rules(jsonb, jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fee_line_apply_rules(jsonb, jsonb) TO service_role;
GRANT EXECUTE ON FUNCTION public.fee_rule_condition_met(jsonb, jsonb) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.fee_assessment_resolve_lines(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app record;
  v_data jsonb;
  v_pl jsonb;
  v_lines jsonb := '[]'::jsonb;
  v_currency text := public.monetary_base_currency();
  v_source text := 'NONE';
  v_basis text := 'NO_FEE_RESOLVED';
  v_renewal boolean;
  v_sector uuid; v_sub uuid; v_cat uuid; v_service uuid;
  v_forms uuid[];
  v_total numeric := 0;
BEGIN
  SELECT id, data, request_kind, entity_id INTO v_app FROM public.applications WHERE id = _application_id;
  IF v_app.id IS NULL THEN
    RETURN jsonb_build_object('found', false, 'lines','[]'::jsonb, 'currency',public.monetary_base_currency(),
                              'basis','NO_FEE_RESOLVED','source','NONE');
  END IF;
  v_data := COALESCE(v_app.data, '{}'::jsonb);

  IF v_app.request_kind = 'POST_LICENSE' THEN
    v_pl := public.post_license_fee_assessment(_application_id);
    v_lines := COALESCE(v_pl->'lines', '[]'::jsonb);
    v_currency := COALESCE(v_pl->>'currency', public.monetary_base_currency());
    v_basis := COALESCE(v_pl->>'basis', 'NO_FEE_RESOLVED');
    RETURN jsonb_build_object(
      'found', true,
      'source', CASE WHEN jsonb_array_length(v_lines) > 0 THEN 'LICENSE_FEE_BINDINGS' ELSE 'NONE' END,
      'basis', v_basis,
      'currency', v_currency,
      'license_id', v_pl->>'license_id',
      'service_id', NULLIF(btrim(COALESCE(v_data->>'service_id','')),''),
      'service_code', v_pl->>'service_code',
      'matter_kind', v_pl->>'matter_kind',
      'entity_id', v_app.entity_id,
      'lines', v_lines,
      'config_snapshot', jsonb_build_object('engine','license_fee_resolve','state', v_pl->>'state'));
  END IF;

  v_renewal := COALESCE(v_data->>'is_renewal','') = 'true'
               OR COALESCE(v_data->>'service_name','') = 'Renew'
               OR COALESCE(v_data->>'service','') = 'Renew';
  v_sector  := NULLIF(btrim(COALESCE(v_data->>'sector_id','')),'')::uuid;
  v_sub     := NULLIF(btrim(COALESCE(v_data->>'sub_sector_id','')),'')::uuid;
  v_cat     := NULLIF(btrim(COALESCE(v_data->>'category_id','')),'')::uuid;
  v_service := NULLIF(btrim(COALESCE(v_data->>'service_id','')),'')::uuid;

  SELECT COALESCE(array_agg(x::uuid), ARRAY[]::uuid[]) INTO v_forms
    FROM (
      SELECT jsonb_array_elements_text(CASE WHEN jsonb_typeof(v_data->'form_template_ids') = 'array'
                                            THEN v_data->'form_template_ids' ELSE '[]'::jsonb END) AS x
      UNION
      SELECT NULLIF(btrim(COALESCE(v_data->>'form_template_id','')),'')
    ) s WHERE x IS NOT NULL AND x <> '';

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'fee_type_code', ft.code,
           'fee_type_id', fc.fee_type_id,
           'description', COALESCE(ft.name, fc.description, 'Fee'),
           'amount', ROUND(COALESCE(fc.amount,0), 2),
           'unit_amount', ROUND(COALESCE(fc.amount,0), 2),
           'quantity', 1,
           'currency', public.monetary_base_currency(),
           'blocking', true,
           'source', 'FEE_COMPONENTS',
           'fee_component_id', fc.id) ORDER BY fc.created_at), '[]'::jsonb)
    INTO v_lines
    FROM public.fee_components fc
    LEFT JOIN public.fee_types ft ON ft.id = fc.fee_type_id
   WHERE fc.application_id = _application_id
     AND (NOT v_renewal OR lower(COALESCE(ft.name, fc.description, '')) LIKE '%renew%');

  IF jsonb_array_length(v_lines) > 0 THEN
    v_source := 'FEE_COMPONENTS';
  ELSE
    IF v_sector IS NULL THEN
      v_lines := '[]'::jsonb;
    ELSE
      WITH ranked AS (
        SELECT f.*,
               (CASE WHEN f.form_id IS NOT NULL AND f.form_id = ANY(v_forms) THEN 16 ELSE 0 END)
             + (CASE WHEN f.service_id IS NOT NULL AND f.service_id = v_service THEN 8 ELSE 0 END)
             + (CASE WHEN f.category_id IS NOT NULL AND f.category_id = v_cat THEN 4 ELSE 0 END)
             + (CASE WHEN f.sub_sector_id IS NOT NULL AND f.sub_sector_id = v_sub THEN 2 ELSE 0 END)
             + (CASE WHEN f.sector_id = v_sector THEN 1 ELSE 0 END) AS specificity
          FROM public.fee_configurations f
         WHERE f.is_active
           AND (f.sector_id = v_sector OR f.sector_id IS NULL)
           AND (f.sub_sector_id IS NULL OR v_sub IS NULL OR f.sub_sector_id = v_sub)
           AND (f.category_id IS NULL OR v_cat IS NULL OR f.category_id = v_cat)
           AND (f.form_id IS NULL OR f.form_id = ANY(v_forms))
           AND (CASE WHEN v_renewal
                     THEN lower(COALESCE(f.fee_type,'')) LIKE '%renew%'
                          AND (f.service_id IS NULL OR f.service_id = v_service)
                     ELSE lower(COALESCE(f.fee_type,'')) NOT LIKE '%renew%'
                          AND (CASE WHEN v_service IS NOT NULL THEN f.service_id = v_service
                                    ELSE f.service_id IS NULL END)
                END)
      ), deduped AS (
        SELECT DISTINCT ON (lower(btrim(COALESCE(fee_type,'')))) *
          FROM ranked
         WHERE COALESCE(btrim(fee_type),'') <> ''
         ORDER BY lower(btrim(COALESCE(fee_type,''))), specificity DESC, name
      )
      SELECT COALESCE(jsonb_agg(jsonb_build_object(
               'fee_type_code', d.fee_type,
               'description', COALESCE(d.name, initcap(replace(d.fee_type,'_',' '))),
               'amount', ROUND(COALESCE(d.amount,0), 2),
               'unit_amount', ROUND(COALESCE(d.amount,0), 2),
               'quantity', 1,
               'currency', COALESCE(d.currency,public.monetary_base_currency()),
               'blocking', true,
               'source', 'FEE_CONFIGURATIONS',
               'fee_configuration_id', d.id,
               'calculation_type', d.calculation_type) ORDER BY d.specificity DESC, d.name), '[]'::jsonb),
             COALESCE(max(d.currency), public.monetary_base_currency())
        INTO v_lines, v_currency
        FROM deduped d;
      IF jsonb_array_length(v_lines) > 0 THEN
        v_source := 'FEE_CONFIGURATIONS';
        -- D1: apply the configuration's active discount/exemption rules.
        SELECT COALESCE(jsonb_agg(public.fee_line_apply_rules(x, v_data) ORDER BY o), '[]'::jsonb)
          INTO v_lines FROM jsonb_array_elements(v_lines) WITH ORDINALITY t(x, o);
      END IF;
    END IF;
  END IF;

  SELECT COALESCE(sum((x->>'amount')::numeric), 0) INTO v_total
    FROM jsonb_array_elements(v_lines) x WHERE COALESCE((x->>'blocking')::boolean, true);

  v_basis := CASE WHEN jsonb_array_length(v_lines) = 0 THEN 'NO_FEE_RESOLVED'
                  WHEN v_total <= 0 THEN 'WAIVED_OR_ZERO_RATED'
                  ELSE 'ASSESSED' END;

  RETURN jsonb_build_object(
    'found', true, 'source', v_source, 'basis', v_basis, 'currency', v_currency,
    'license_id', NULLIF(btrim(COALESCE(v_data->>'license_id','')),''),
    'service_id', v_service, 'entity_id', v_app.entity_id,
    'matter_kind', NULL, 'service_code', NULL,
    'lines', v_lines,
    'config_snapshot', jsonb_build_object(
      'engine','fee_assessment_resolve_lines', 'renewal', v_renewal,
      'sector_id', v_sector, 'sub_sector_id', v_sub, 'category_id', v_cat,
      'service_id', v_service, 'form_ids', to_jsonb(v_forms)));
END $function$;