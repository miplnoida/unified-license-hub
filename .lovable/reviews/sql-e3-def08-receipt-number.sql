-- DEF-E3-08 (owner approved 2026-12-01): payment notices use the real receipt number when one exists
-- (payment row, else the issued non-voided receipt); otherwise receipt_number stays empty and the
-- transaction reference is carried separately as payment_reference. No payment/receipt rows are changed.
CREATE OR REPLACE FUNCTION public.trg_notify_payment()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_event text; v_ref text; v_rcpt text;
BEGIN
  IF TG_OP = 'INSERT' AND lower(coalesce(NEW.status, '')) IN ('pending', 'unpaid', 'due') THEN
    v_event := 'payment.required';
  ELSIF TG_OP = 'UPDATE' AND NEW.status IS DISTINCT FROM OLD.status
        AND lower(NEW.status) IN ('paid', 'completed', 'success', 'verified') THEN
    v_event := 'payment.received';
  END IF;
  IF v_event IS NULL THEN RETURN NEW; END IF;
  SELECT application_number INTO v_ref FROM public.applications WHERE id = NEW.application_id;
  SELECT receipt_number INTO v_rcpt FROM public.payment_receipts
   WHERE payment_id = NEW.id AND voided_at IS NULL ORDER BY created_at LIMIT 1;
  v_rcpt := coalesce(NULLIF(NEW.receipt_number, ''), v_rcpt, '');
  PERFORM public.notif_enqueue(
    v_event, 'payment', NEW.id, coalesce(NULLIF(v_rcpt, ''), NEW.transaction_ref, v_ref),
    CASE WHEN NEW.application_id IS NULL THEN '/payments' ELSE '/applications/' || NEW.application_id END,
    jsonb_build_object(
      'application_number', coalesce(v_ref, ''), 'amount', NEW.amount,
      'currency', coalesce(NEW.currency, public.monetary_base_currency()), 'status', NEW.status,
      'receipt_number', v_rcpt,
      'payment_reference', coalesce(NEW.transaction_ref, ''),
      'transaction_ref', coalesce(NEW.transaction_ref, ''),
      'payer_user_id', NEW.user_id
    ),
    v_event
  );
  RETURN NEW;
END;
$function$;
