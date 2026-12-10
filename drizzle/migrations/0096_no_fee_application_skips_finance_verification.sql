-- 0096: an approved application with nothing payable and no payment on record does not wait for Finance.
-- Rollback: .lovable/reviews/payments/rollback-0096.sql

-- (3) Has Finance verified the full payable amount? The only payment input to institution creation.
CREATE OR REPLACE FUNCTION public.payment_finance_verified_in_full(_application_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.payments p
     WHERE p.application_id = _application_id
       AND lower(p.status) IN ('success','completed','paid','verified')
       AND public.payment_satisfies_requirement(p.payment_method, p.created_at)
       AND (
            -- recorded before the Finance step existed: previous standing kept
            (p.finance_status IS NULL AND p.created_at < public.payment_finance_cutover())
         OR p.amount = 0
         OR (p.finance_status = 'verified'
             AND COALESCE(public.payment_application_outstanding(_application_id), 0) <= 0)
       ))
      -- Nothing payable and nothing declared: there is nothing for Finance to verify.
      OR (public.payment_nothing_payable(_application_id)
          AND NOT EXISTS (SELECT 1 FROM public.payments px
                           WHERE px.application_id = _application_id
                             AND COALESCE(px.status,'') <> 'cancelled'))
$$;