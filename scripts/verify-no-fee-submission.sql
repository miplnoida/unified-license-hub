-- Read-only check of the "nothing payable" submission rule (0095). Raises on any failure.
DO $$
DECLARE r record; v_n int := 0;
BEGIN
  -- 1. An application whose fee resolves to a positive amount and has no payment is never eligible.
  FOR r IN
    SELECT a.id FROM public.applications a
     WHERE NOT EXISTS (SELECT 1 FROM public.payments p WHERE p.application_id = a.id)
       AND NOT EXISTS (SELECT 1 FROM public.fee_assessments fa WHERE fa.application_id = a.id)
     ORDER BY a.created_at DESC LIMIT 300
  LOOP
    IF (SELECT COALESCE(sum((x->>'amount')::numeric),0)
          FROM jsonb_array_elements(public.fee_assessment_resolve_lines(r.id)->'lines') x
         WHERE COALESCE((x->>'blocking')::boolean, true)) > 0 THEN
      v_n := v_n + 1;
      IF public.payment_submission_eligible(r.id) THEN
        RAISE EXCEPTION 'CHECK 1 FAILED: unpaid fee-bearing application % is eligible', r.id;
      END IF;
    END IF;
  END LOOP;
  IF v_n = 0 THEN RAISE EXCEPTION 'CHECK 1 had no fee-bearing unpaid application to test'; END IF;
  RAISE NOTICE 'CHECK 1 passed on % unpaid fee-bearing applications', v_n;

  -- 2. A positive fee record is never "nothing payable", even when fully paid.
  IF EXISTS (SELECT 1 FROM public.fee_assessments fa
              WHERE fa.status <> 'VOID' AND fa.assessed_total > 0
                AND public.payment_nothing_payable(fa.application_id)
                AND fa.assessed_at = (SELECT max(f2.assessed_at) FROM public.fee_assessments f2
                                       WHERE f2.application_id = fa.application_id AND f2.status <> 'VOID')) THEN
    RAISE EXCEPTION 'CHECK 2 FAILED: a positive fee record counted as nothing payable';
  END IF;
  RAISE NOTICE 'CHECK 2 passed';

  -- 3. Post-licence requests and renewals without a fee record are never "nothing payable".
  IF EXISTS (SELECT 1 FROM public.applications a
              WHERE (a.request_kind = 'POST_LICENSE' OR a.data->>'is_renewal' = 'true')
                AND NOT EXISTS (SELECT 1 FROM public.fee_assessments fa WHERE fa.application_id = a.id AND fa.status <> 'VOID')
                AND public.payment_nothing_payable(a.id)) THEN
    RAISE EXCEPTION 'CHECK 3 FAILED: a post-licence or renewal request counted as nothing payable';
  END IF;
  RAISE NOTICE 'CHECK 3 passed';

  -- 4. The check is not callable by applicants or the public.
  IF has_function_privilege('authenticated', 'public.payment_nothing_payable(uuid)', 'EXECUTE')
     OR has_function_privilege('anon', 'public.payment_nothing_payable(uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'CHECK 4 FAILED: payment_nothing_payable is callable from the browser';
  END IF;
  RAISE NOTICE 'CHECK 4 passed';

  -- 5. Finance verification is skipped only for nothing payable with no payment on record.
  IF EXISTS (SELECT 1 FROM public.applications a
              WHERE public.payment_finance_verified_in_full(a.id)
                AND NOT EXISTS (SELECT 1 FROM public.payments p WHERE p.application_id = a.id
                                 AND lower(p.status) IN ('success','completed','paid','verified'))
                AND (NOT public.payment_nothing_payable(a.id)
                     OR EXISTS (SELECT 1 FROM public.payments p WHERE p.application_id = a.id AND p.status <> 'cancelled'))) THEN
    RAISE EXCEPTION 'CHECK 5 FAILED: Finance verification skipped for an application with a fee or a declared payment';
  END IF;
  -- A declared, unverified payment always keeps the Finance step.
  IF EXISTS (SELECT 1 FROM public.payments p
              WHERE p.status = 'pending_verification' AND public.payment_finance_verified_in_full(p.application_id)
                AND NOT EXISTS (SELECT 1 FROM public.payments q WHERE q.application_id = p.application_id
                                 AND lower(q.status) IN ('success','completed','paid','verified'))) THEN
    RAISE EXCEPTION 'CHECK 5 FAILED: a declared payment awaiting Finance counted as verified';
  END IF;
  RAISE NOTICE 'CHECK 5 passed';
END $$;
