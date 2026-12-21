-- Undo for migration 0140 (server-side configuration rules).
ALTER TABLE public.approval_workflows DROP CONSTRAINT IF EXISTS approval_workflows_name_not_blank;
ALTER TABLE public.approval_steps DROP CONSTRAINT IF EXISTS approval_steps_name_not_blank;
ALTER TABLE public.fee_configurations DROP CONSTRAINT IF EXISTS fee_configurations_name_not_blank;
ALTER TABLE public.fee_configurations DROP CONSTRAINT IF EXISTS fee_configurations_amount_not_negative;
DROP INDEX IF EXISTS public.fee_configurations_unique_active_scope_type;
