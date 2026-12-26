-- Undo: both workflows are switched off, so no new application picks them, and applications still waiting at stage 1 leave them.
-- Nothing filed or paid is touched. Applications already passed on finish where they are; time-tracking history is kept by design.
DO $u$ DECLARE w uuid[]:=ARRAY['b7d20e00-0000-4000-8000-000000000001','b7d20e00-0000-4000-8000-000000000002']::uuid[]; ids uuid[]; BEGIN
 PERFORM set_config('app.workflow_mutation_context','trusted',true);
 UPDATE public.approval_workflows SET is_active=false WHERE id=ANY(w);
 SELECT array_agg(i.entity_id) INTO ids FROM public.workflow_instances i JOIN public.approval_steps s ON s.id=i.current_step_id WHERE i.workflow_id=ANY(w) AND i.status='active' AND s.step_order=1;
 UPDATE public.workflow_instances SET status='cancelled' WHERE workflow_id=ANY(w) AND status='active' AND entity_id=ANY(ids);
 UPDATE public.applications SET workflow_id=NULL,current_step_id=NULL WHERE id=ANY(ids);
END $u$;
