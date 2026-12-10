-- Rollback of 0095_no_fee_application_submission: restore the previous submission rule.
CREATE OR REPLACE FUNCTION public.payment_submission_eligible(_application_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT public.application_has_settled_payment(_application_id)
      OR EXISTS (
        SELECT 1 FROM public.payments p
         WHERE p.application_id = _application_id
           AND p.mode = 'offline' AND p.status = 'pending_verification'
           AND p.finance_status = 'pending' AND p.declared_at IS NOT NULL
           AND EXISTS (SELECT 1 FROM public.payment_attachments a WHERE a.payment_id = p.id)
           AND p.amount >= COALESCE(public.payment_application_outstanding(_application_id), p.amount))
$$;
DROP FUNCTION IF EXISTS public.payment_nothing_payable(uuid);
