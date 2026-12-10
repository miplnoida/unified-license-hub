-- P2 (D-ISO-03) "Verify payments" cannot be ticked for any role: the role screen lists the
-- permissions table, which has only view / create / edit for fee_management, while the
-- server checks fee_management.verify_payment (sec_permissions 7eb0986b-...).
-- Adds the missing action to the screen's catalogue. Grants it to nobody.
-- NOT APPLIED. Needs separate approval.

INSERT INTO public.permission_actions (module_id, key, label, description, sort_order, is_system, audience, is_active)
SELECT m.module_id, 'verify_payment', 'Verify payments',
       'Confirm that a payment was received, or mark it as not received, for records of the officer''s own regulators.',
       40, true, 'internal', true
  FROM (SELECT DISTINCT module_id FROM public.permission_actions pa
          JOIN public.permissions p ON p.action_id = pa.id WHERE p.module = 'fee_management') m
ON CONFLICT (module_id, key) DO NOTHING;

INSERT INTO public.permissions (name, module, description, action_id, enforced, deprecated)
SELECT 'verify_payment', 'fee_management', 'Verify payments', pa.id, true, false
  FROM public.permission_actions pa
  JOIN public.permissions p0 ON p0.module = 'fee_management' AND p0.action_id IS NOT NULL
  JOIN public.permission_actions pa0 ON pa0.id = p0.action_id AND pa0.module_id = pa.module_id
 WHERE pa.key = 'verify_payment'
 LIMIT 1
ON CONFLICT (module, name) DO NOTHING;
