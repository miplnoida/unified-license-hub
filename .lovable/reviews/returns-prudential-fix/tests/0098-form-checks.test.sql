-- Behaviour test for migration 0098 (rolled back). Permission check stubbed; audit recorded to a temp table.
CREATE TEMP TABLE _calls (kind text, key text);
DROP FUNCTION IF EXISTS public.create_audit_log(text, uuid, text, jsonb);
CREATE FUNCTION public.create_audit_log(_entity_type text, _entity_id uuid, _action text, _metadata jsonb DEFAULT NULL)
RETURNS void LANGUAGE sql AS $$ INSERT INTO _calls VALUES ('audit:' || _action, _metadata::text) $$;
CREATE OR REPLACE FUNCTION public.returns_require(_action text) RETURNS void LANGUAGE sql AS $$ SELECT $$;

DO $$
DECLARE tpl uuid := gen_random_uuid(); id1 uuid; ok boolean;
BEGIN
  INSERT INTO public.form_templates(id, name, form_type, sector, sub_sector, category, service, status, form_order, legacy_mapping_status)
  VALUES (tpl, 'Balance sheet', 'return', '-', '-', '-', '-', 'published', 1, 'NONE');
  INSERT INTO public.form_field_definitions(template_id, field_key, is_published, is_active)
  VALUES (tpl, 'total_assets', true, true), (tpl, 'total_liabilities', true, true), (tpl, 'equity', true, true);

  id1 := public.returns_save_form_check(NULL, tpl, 'bs_balance', 'Balance sheet balances',
           'Assets {lhs} must equal liabilities plus equity {rhs} (difference {diff})',
           'total_assets', ARRAY['total_liabilities','equity', ' '], 0.01, 'ERROR', true, true);
  SELECT rule_code = 'BS_BALANCE' AND expression = 'total_assets = equity + total_liabilities'
         OR expression = 'total_assets = total_liabilities + equity'
    INTO ok FROM public.return_form_validation_rules WHERE id = id1;
  IF NOT ok THEN RAISE EXCEPTION 'check not stored as expected'; END IF;

  BEGIN
    PERFORM public.returns_save_form_check(NULL, tpl, 'BAD', 'Unknown field check', 'Message long enough here',
      'total_assets', ARRAY['not_a_field'], 0, 'ERROR', true, true);
    RAISE EXCEPTION 'unknown field accepted';
  EXCEPTION WHEN invalid_parameter_value THEN RAISE NOTICE 'unknown field refused: %', SQLERRM;
  END;
  BEGIN
    PERFORM public.returns_save_form_check(NULL, tpl, 'WARN', 'Blocking warning', 'Message long enough here',
      'total_assets', ARRAY['equity'], 0, 'WARNING', true, true);
    RAISE EXCEPTION 'blocking warning accepted';
  EXCEPTION WHEN invalid_parameter_value THEN RAISE NOTICE 'blocking warning refused';
  END;
  BEGIN
    PERFORM public.returns_save_form_check(NULL, tpl, 'BS_BALANCE', 'Duplicate code', 'Message long enough here',
      'total_assets', ARRAY['equity'], 0, 'ERROR', true, true);
    RAISE EXCEPTION 'duplicate code accepted';
  EXCEPTION WHEN unique_violation THEN RAISE NOTICE 'duplicate refused: %', SQLERRM;
  END;

  PERFORM public.returns_set_form_check_active(id1, false, 'Superseded by new template');
  IF (SELECT is_active FROM public.return_form_validation_rules WHERE id = id1) THEN
    RAISE EXCEPTION 'deactivation not applied';
  END IF;
  IF (SELECT count(*) FROM _calls WHERE kind IN ('audit:CREATE','audit:DEACTIVATE')) <> 2 THEN
    RAISE EXCEPTION 'changes not audited';
  END IF;
  RAISE NOTICE 'ALL 0098 CHECKS PASSED';
END $$;
