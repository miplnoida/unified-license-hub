-- Undo: removes the publication permission from the Enforcement Supervisor role.
DELETE FROM public.sec_role_permissions rp USING public.sec_roles r, public.sec_permissions p, public.sec_modules m
WHERE rp.role_id=r.id AND rp.permission_id=p.id AND p.module_id=m.id AND m.key='enforcement_management' AND p.key='publish' AND r.key='enforcement_supervisor';
