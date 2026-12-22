-- Rollback for 0198: removes the in-app rejection notice raised from the workflow.
DROP TRIGGER IF EXISTS trg_application_rejection_notice ON public.approval_actions;
DROP FUNCTION IF EXISTS public.trg_application_rejection_notice();
