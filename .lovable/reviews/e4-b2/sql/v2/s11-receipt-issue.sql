-- S11 (DEF-E4-07) - receipt issue authority. NOT APPLIED. Grants unchanged.
CREATE OR REPLACE FUNCTION public.payment_receipt_issue(_payment_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_pay record; v_asmt record; v_al record;
  v_id uuid; v_no text; v_inv text; v_void timestamptz;
  v_name text; v_email text;
  v_breakdown jsonb; v_aid uuid; v_alloc numeric; v_src text; v_ccy text; v_fx jsonb;
BEGIN
  IF NOT public.fee_can_view_payment(v_uid, _payment_id) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE = '42501',
      DETAIL = 'You do not have access to this payment.';
  END IF;
  -- S11 (DEF-E4-07): view access alone no longer issues a receipt. Allowed: the payer for their
  -- own payment (the application journey does this right after settlement), finance staff with
  -- fee_management.edit, or a Super Administrator. Reading an already issued receipt is unchanged.
  IF NOT (public.is_super_admin(v_uid)
          OR public.has_permission(v_uid, 'fee_management', 'edit')
          OR EXISTS (SELECT 1 FROM public.payments py WHERE py.id = _payment_id AND py.user_id = v_uid)
          OR EXISTS (SELECT 1 FROM public.payment_receipts r WHERE r.payment_id = _payment_id)) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE = '42501',
      DETAIL = 'Issuing a receipt requires finance authority.';
  END IF;

  SELECT * INTO v_pay FROM public.payments WHERE id = _payment_id FOR UPDATE;
  IF v_pay.id IS NULL THEN RAISE EXCEPTION 'PAYMENT_NOT_FOUND' USING ERRCODE = 'P0002'; END IF;
  IF COALESCE(v_pay.status,'') NOT IN ('success','completed','paid','verified') THEN
    RAISE EXCEPTION 'PAYMENT_NOT_SETTLED' USING ERRCODE = '22023',
      DETAIL = 'A receipt can only be issued for a settled payment.';
  END IF;

  v_ccy := upper(NULLIF(btrim(COALESCE(v_pay.currency,'')),''));
  IF v_ccy IS NULL THEN
    RAISE EXCEPTION 'PAYMENT_CURRENCY_MISSING' USING ERRCODE = '22023',
      DETAIL = 'A receipt cannot be issued for a payment with no recorded currency.';
  END IF;

  SELECT id, receipt_number, invoice_number, voided_at
    INTO v_id, v_no, v_inv, v_void
    FROM public.payment_receipts WHERE payment_id = _payment_id
   ORDER BY created_at LIMIT 1;
  IF v_id IS NOT NULL THEN
    RETURN jsonb_build_object('ok', true, 'receipt_id', v_id,
      'receipt_number', v_no, 'invoice_number', v_inv, 'issued', false,
      'voided', v_void IS NOT NULL);
  END IF;

  SELECT * INTO v_al FROM public.fee_payment_allocations a
   WHERE a.payment_id = _payment_id
   ORDER BY (a.reversed_at IS NULL) DESC, a.allocated_at LIMIT 1;
  IF v_al.id IS NOT NULL THEN
    v_aid := v_al.assessment_id; v_alloc := v_al.amount; v_src := 'ALLOCATION';
  END IF;

  IF v_aid IS NULL THEN
    SELECT le.assessment_id, le.amount, 'LEDGER'
      INTO v_aid, v_alloc, v_src
      FROM public.fee_ledger_entries le
     WHERE le.payment_id = _payment_id AND le.assessment_id IS NOT NULL
     ORDER BY le.created_at LIMIT 1;
  END IF;

  IF v_aid IS NULL THEN
    RAISE EXCEPTION 'NO_ASSESSMENT_LINEAGE' USING ERRCODE = '22023',
      DETAIL = 'This payment has no assessment or ledger lineage, so no receipt can be issued.';
  END IF;

  SELECT * INTO v_asmt FROM public.fee_assessments WHERE id = v_aid;

  SELECT COALESCE(NULLIF(btrim(pr.full_name),''), NULLIF(btrim(pr.email),''), 'Payer'),
         NULLIF(btrim(pr.email),'')
    INTO v_name, v_email FROM public.profiles pr WHERE pr.id = v_pay.user_id;
  v_name := COALESCE(v_name, 'Payer');

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'line_no', l.line_no, 'description', l.description,
           'fee_type_code', l.fee_type_code, 'amount', l.amount,
           'currency', l.currency) ORDER BY l.line_no), '[]'::jsonb)
    INTO v_breakdown FROM public.fee_assessment_lines l WHERE l.assessment_id = v_aid;

  v_fx := CASE WHEN v_al.fx_conversion_id IS NULL AND v_al.fx_rate IS NULL THEN NULL
               ELSE jsonb_build_object(
                 'cross_currency', true,
                 'paid_amount', v_al.source_amount, 'paid_currency', v_al.source_currency,
                 'applied_amount', v_al.amount, 'applied_currency', v_al.currency,
                 'rate', v_al.fx_rate, 'fx_rate_id', v_al.fx_rate_id,
                 'quote_convention', v_al.fx_quote_convention,
                 'fx_effective_date', v_al.fx_effective_date,
                 'fx_conversion_id', v_al.fx_conversion_id,
                 'rounding_difference', v_al.rounding_difference,
                 'base_amount', v_al.base_amount, 'base_currency', v_al.base_currency)
          END;

  INSERT INTO public.payment_receipts(
    payment_id, application_id, issued_to_name, issued_to_email,
    amount, currency, subtotal, tax_amount, total_amount, fee_breakdown,
    payment_method, payment_reference, payment_channel, paid_at, issued_by, snapshot)
  VALUES (
    _payment_id, v_pay.application_id, v_name, v_email,
    ROUND(COALESCE(v_pay.amount,0),2), v_ccy,
    ROUND(COALESCE(v_pay.amount,0),2), 0, ROUND(COALESCE(v_pay.amount,0),2),
    COALESCE(v_breakdown,'[]'::jsonb),
    v_pay.payment_method, COALESCE(v_pay.transaction_ref, v_pay.receipt_number),
    v_pay.payment_channel,
    COALESCE(v_pay.paid_at, v_pay.payment_date::timestamptz, v_pay.created_at, now()),
    v_uid,
    jsonb_build_object(
      'payment_id', _payment_id, 'payment_status', v_pay.status,
      'payment_amount', ROUND(COALESCE(v_pay.amount,0),2),
      'payment_currency', v_ccy,
      'payment_method', v_pay.payment_method,
      'payment_reference', COALESCE(v_pay.transaction_ref, v_pay.receipt_number),
      'assessment_id', v_aid, 'lineage_source', v_src,
      'allocated_amount', ROUND(COALESCE(v_alloc,0),2),
      'fx', v_fx,
      'assessment', jsonb_build_object(
        'assessment_number', v_asmt.assessment_number,
        'assessed_total', v_asmt.assessed_total,
        'currency', v_asmt.currency,
        'status_at_issue', v_asmt.status,
        'basis', v_asmt.basis,
        'resolution_source', v_asmt.resolution_source,
        'assessed_at', v_asmt.assessed_at,
        'config_snapshot', v_asmt.config_snapshot),
      'fee_lines', COALESCE(v_breakdown,'[]'::jsonb),
      'issued_source','SERVER'))
  RETURNING id, receipt_number, invoice_number INTO v_id, v_no, v_inv;

  INSERT INTO public.audit_logs(user_id, action, entity_type, entity_id, new_value)
  VALUES (v_uid, 'payment.receipt.issued', 'payment_receipt', v_id,
          jsonb_build_object('payment_id', _payment_id, 'receipt_number', v_no,
                             'amount', ROUND(COALESCE(v_pay.amount,0),2),
                             'currency', v_ccy, 'assessment_id', v_aid,
                             'lineage_source', v_src, 'cross_currency', v_fx IS NOT NULL));

  RETURN jsonb_build_object('ok', true, 'receipt_id', v_id,
    'receipt_number', v_no, 'invoice_number', v_inv, 'issued', true,
    'assessment_id', v_aid, 'lineage_source', v_src, 'voided', false);
END $function$;
