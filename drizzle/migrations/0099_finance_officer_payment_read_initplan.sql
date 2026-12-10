DROP POLICY IF EXISTS "Finance reviewers read payments in their regulators" ON public.payments;
CREATE POLICY "Finance reviewers read payments in their regulators"
ON public.payments
FOR SELECT
TO authenticated
USING (public.payment_finance_can_read((select auth.uid()), id));