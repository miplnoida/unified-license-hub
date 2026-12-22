-- Owner decision 2026-12-22: the enforcement publication permission is held by the Enforcement Supervisor role only.
INSERT INTO public.sec_role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM public.sec_roles r
JOIN public.sec_modules m ON m.key = 'enforcement_management'
JOIN public.sec_permissions p ON p.module_id = m.id AND p.key = 'publish'
WHERE r.key = 'enforcement_supervisor'
ON CONFLICT (role_id, permission_id) DO NOTHING;