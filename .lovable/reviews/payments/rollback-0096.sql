-- Rollback of 0096_no_fee_application_skips_finance_verification: restore the previous Finance rule.
CREATE OR REPLACE FUNCTION public.payment_finance_verified_in_full(_application_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.payments p
     WHERE p.application_id = _application_id
       AND lower(p.status) IN ('success','completed','paid','verified')
       AND public.payment_satisfies_requirement(p.payment_method, p.created_at)
       AND (
            (p.finance_status IS NULL AND p.created_at < public.payment_finance_cutover())
         OR p.amount = 0
         OR (p.finance_status = 'verified'
             AND COALESCE(public.payment_application_outstanding(_application_id), 0) <= 0)
       ))
$$;
