-- Undo DEF-E4-15: stop logging profile changes. Entries already written stay (the log is append-only).
DROP TRIGGER IF EXISTS trg_profiles_audit_changes ON public.profiles;
DROP FUNCTION IF EXISTS public.trg_profiles_audit_changes();
