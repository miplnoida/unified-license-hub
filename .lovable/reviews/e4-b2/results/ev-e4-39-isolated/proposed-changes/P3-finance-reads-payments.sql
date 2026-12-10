-- P3 (D-ISO-09, same as DEF-E3-82) A Finance officer holding only "Verify payments" sees no payments:
-- the read rule on payments admits only the payer, Admin and Super Admin.
-- Adds a read rule with the same authority the verification command already enforces
-- (payment_finance_decide): the permission AND coverage of the application's regulator.
-- Read only; no write is opened. SECURITY CHANGE - NOT APPLIED. Needs separate approval.

CREATE POLICY "Finance verifiers read payments of their regulators"
  ON public.payments FOR SELECT TO authenticated
  USING (
    public.has_permission(auth.uid(), 'fee_management', 'verify_payment')
    AND application_id IS NOT NULL
    AND EXISTS (SELECT 1 FROM public.applications a
                 WHERE a.id = payments.application_id
                   AND public.sec_actor_covers_regulators(auth.uid(), ARRAY[a.regulator_id]))
  );
-- Review points before approval: (1) applications is read here under the caller's own read rules -
-- confirm a Finance verifier can read applications of their regulators, otherwise wrap the lookup in a
-- SECURITY DEFINER helper; (2) penalty payments (subject = enforcement action) are not covered by this rule.
