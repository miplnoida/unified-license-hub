-- Undo: restores the identical role row (same id, same timestamp).
INSERT INTO public.user_roles (id, user_id, role, created_at)
VALUES ('c99423c8-c72f-46ef-939a-e87d5603fb30', '9231f773-da9e-40ae-aef2-af50312faf36',
        'super_admin'::public.app_role, '2026-11-30 08:01:42.575711+00')
ON CONFLICT (user_id, role) DO NOTHING;
