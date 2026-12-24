-- Licence history is evidence: only the governed commands (which run with owner rights) write it.
DROP POLICY IF EXISTS license_actions_insert ON public.license_actions;
REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON public.license_actions FROM anon, authenticated;