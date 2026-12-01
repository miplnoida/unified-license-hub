-- Undo E4-B1 A1 (needs separate owner approval)
UPDATE public.cert_nonproduction_guard SET reset_enabled = true, updated_at = now() WHERE id = true;
