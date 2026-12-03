-- Approval package v8, DS-7 preventive controls (owner approval 2026-12-03 09:19 UTC).
-- No payments row is modified by this migration.
-- Rollback: none that lets a simulated payment count as genuine. The production refusal alone may be removed by
-- re-creating complete_or_get_application_payment without the is_production_environment() block.

-- One rule for "does this payment count toward a payment requirement".
-- No payment provider has ever been connected, so every 'online' payment recorded before this change was
-- completed by the simulation routine; those legacy rows are recognised by date instead of being rewritten.
CREATE OR REPLACE FUNCTION public.payment_is_simulated(_method text, _created_at timestamptz)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path TO 'public' AS $$
  SELECT lower(coalesce(_method,'')) = 'simulated'
      OR (lower(coalesce(_method,'')) = 'online' AND _created_at < timestamptz '2026-12-03 09:35:00+00')
$$;

CREATE OR REPLACE FUNCTION public.payment_satisfies_requirement(_method text, _created_at timestamptz)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT NOT (public.is_production_environment() AND public.payment_is_simulated(_method, _created_at))
$$;

CREATE OR REPLACE FUNCTION public.application_has_settled_payment(_application_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.payments p
     WHERE p.application_id = _application_id
       AND lower(p.status) IN ('success','completed','paid','verified')
       AND public.payment_satisfies_requirement(p.payment_method, p.created_at))
$$;

REVOKE EXECUTE ON FUNCTION public.payment_is_simulated(text, timestamptz) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.payment_satisfies_requirement(text, timestamptz) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.application_has_settled_payment(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.payment_is_simulated(text, timestamptz) TO service_role;
GRANT EXECUTE ON FUNCTION public.payment_satisfies_requirement(text, timestamptz) TO service_role;
GRANT EXECUTE ON FUNCTION public.application_has_settled_payment(uuid) TO service_role;

DO $mig$
DECLARE d text; n text;
BEGIN
  -- Simulation routine: refuse in production, label what it completes.
  d := pg_get_functiondef('public.complete_or_get_application_payment(uuid, numeric)'::regprocedure);
  n := regexp_replace(d,
    $re$(RETURN jsonb_build_object\('action','block','code','FORBIDDEN','message','You do not have access to this application\.'\);\s+END IF;)$re$,
    $r$\1

  IF public.is_production_environment() THEN
    RETURN jsonb_build_object('action','block','code','SIMULATED_PAYMENT_UNAVAILABLE',
      'message','Online payment is not available. Please use an offline payment method.');
  END IF;$r$);
  IF n = d THEN RAISE EXCEPTION 'DS-7: access check anchor not found'; END IF;
  d := n;
  n := replace(d, $r$'initiated', 'online', v_txn)$r$, $r$'initiated', 'simulated', v_txn)$r$);
  IF n = d THEN RAISE EXCEPTION 'DS-7: insert anchor not found'; END IF;
  d := n;
  n := regexp_replace(d, $re$SET status = 'completed', paid_at = COALESCE\(p\.paid_at, now\(\)\),$re$,
    $r$SET status = 'completed', paid_at = COALESCE(p.paid_at, now()), payment_method = 'simulated',$r$);
  IF n = d THEN RAISE EXCEPTION 'DS-7: completion anchor not found'; END IF;
  EXECUTE n;

  -- Licence issue: the payment gate uses the shared rule.
  d := pg_get_functiondef('public.provision_application_entity(uuid)'::regprocedure);
  n := regexp_replace(d,
    $re$SELECT EXISTS \(\s*SELECT 1 FROM public\.payments\s+WHERE application_id = _application_id\s+AND status IN \('success','completed','paid','verified'\)\s*\) INTO v_paid;$re$,
    $r$SELECT EXISTS (
    SELECT 1 FROM public.payments
     WHERE application_id = _application_id
       AND status IN ('success','completed','paid','verified')
       AND public.payment_satisfies_requirement(payment_method, created_at)
  ) INTO v_paid;$r$);
  IF n = d THEN RAISE EXCEPTION 'DS-7: licence issue payment gate not found'; END IF;
  EXECUTE n;
END $mig$;