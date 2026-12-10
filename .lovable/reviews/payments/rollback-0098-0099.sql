-- Rollback for 0098_finance_officer_payment_read and 0099_finance_officer_payment_read_initplan
DROP POLICY IF EXISTS "Finance reviewers read payments in their regulators" ON public.payments;
DROP FUNCTION IF EXISTS public.payment_finance_can_read(uuid, uuid);
-- Role created by data change on 2026-12-10 (no account holds it at creation):
-- DELETE FROM public.sec_role_permissions WHERE role_id = (SELECT id FROM public.sec_roles WHERE key = 'finance_officer');
-- DELETE FROM public.sec_roles WHERE key = 'finance_officer';
