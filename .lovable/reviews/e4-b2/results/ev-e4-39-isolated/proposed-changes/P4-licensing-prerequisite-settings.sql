-- P4 (D-ISO-08) No screen exists for the fee / fit-and-proper declaration (licensing_gate_configs), and
-- signed-in users hold no table privileges on it, so a screen cannot be added without this change.
-- Until a regulator has a declaration, every final approval is refused (BUSINESS_CONFIGURATION_REQUIRED).
-- The row rules already exist (Super Admin or system_settings.edit may write; staff may read).
-- NOT APPLIED. Needs separate approval; the admin screen (Admin > Licensing prerequisites) follows it.

GRANT SELECT, INSERT, UPDATE ON public.licensing_gate_configs TO authenticated;
GRANT ALL ON public.licensing_gate_configs TO service_role;
