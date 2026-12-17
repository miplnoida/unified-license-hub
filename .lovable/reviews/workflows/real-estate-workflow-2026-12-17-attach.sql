WITH cfg AS (
  SELECT set_config('app.workflow_mutation_context', 'trusted', true) AS v
), inst AS (
  INSERT INTO public.workflow_instances (workflow_id, entity_type, entity_id, current_step_id, status)
  SELECT 'ca9bbe0a-6d29-40b4-891b-861a214070c2', 'application', '3dd587b4-f3aa-4c52-819d-5ae567309bf5', '0c82cbe9-87c8-42ef-a5b9-f71e1e603745', 'active' FROM cfg
  RETURNING id
)
UPDATE public.applications a
   SET workflow_id = 'ca9bbe0a-6d29-40b4-891b-861a214070c2', current_step_id = '0c82cbe9-87c8-42ef-a5b9-f71e1e603745', updated_at = now()
  FROM cfg, inst
 WHERE a.id = '3dd587b4-f3aa-4c52-819d-5ae567309bf5' AND a.status = 'submitted' AND a.workflow_id IS NULL AND cfg.v = 'trusted';
