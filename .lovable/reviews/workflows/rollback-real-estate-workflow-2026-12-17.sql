-- Rollback (NOT executed). Run only if the workflow must be withdrawn before any decision is taken.
-- 1. Detach APP-2026-002050 (only while still submitted and undecided).
WITH cfg AS (SELECT set_config('app.workflow_mutation_context','trusted',true) AS v),
inst AS (
  UPDATE public.workflow_instances SET status='cancelled', completed_at=now(), updated_at=now()
   WHERE entity_id='3dd587b4-f3aa-4c52-819d-5ae567309bf5' AND entity_type='application' AND workflow_id='ca9bbe0a-6d29-40b4-891b-861a214070c2' AND status='active'
  RETURNING id)
UPDATE public.applications a SET workflow_id=NULL, current_step_id=NULL, updated_at=now()
  FROM cfg WHERE a.id='3dd587b4-f3aa-4c52-819d-5ae567309bf5' AND a.status='submitted' AND a.workflow_id='ca9bbe0a-6d29-40b4-891b-861a214070c2' AND cfg.v='trusted';
-- 2. Retire the workflow (history kept; nothing deleted).
UPDATE public.approval_workflows SET is_active=false, retired_at=now(), retirement_reason='Withdrawn at owner request', updated_at=now()
 WHERE id='ca9bbe0a-6d29-40b4-891b-861a214070c2';
