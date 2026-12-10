-- Rollback of P2. Removes the catalogue entry; role ticks made through the screen go with it (cascade).
DELETE FROM public.permissions WHERE module = 'fee_management' AND name = 'verify_payment';
DELETE FROM public.permission_actions pa
 WHERE pa.key = 'verify_payment'
   AND pa.module_id IN (SELECT DISTINCT pa2.module_id FROM public.permission_actions pa2
                          JOIN public.permissions p ON p.action_id = pa2.id WHERE p.module = 'fee_management');
