CREATE TEMP TABLE reh ON COMMIT DROP AS SELECT (SELECT md5(string_agg((to_jsonb(a)-ARRAY['workflow_id','current_step_id','updated_at'])::text,'' ORDER BY a.id)) FROM public.applications a)||(SELECT md5(string_agg(to_jsonb(p)::text,'' ORDER BY p.id)) FROM public.payments p)||(SELECT md5(string_agg(to_jsonb(s)::text,'' ORDER BY s.id)) FROM public.approval_steps s) h;
CREATE TEMP TABLE reh_a ON COMMIT DROP AS SELECT a.id FROM public.applications a JOIN public.approval_steps s ON s.id=a.current_step_id WHERE a.workflow_id::text LIKE 'b7d20e00-%' AND s.step_order=1;
-- Undo: both workflows are switched off, so no new application picks them, and applications still waiting at stage 1 leave them.
-- Nothing filed or paid is touched. Applications already passed on finish where they are; time-tracking history is kept by design.
DO $u$ DECLARE w uuid[]:=ARRAY['b7d20e00-0000-4000-8000-000000000001','b7d20e00-0000-4000-8000-000000000002']::uuid[]; ids uuid[]; BEGIN
 PERFORM set_config('app.workflow_mutation_context','trusted',true);
 UPDATE public.approval_workflows SET is_active=false WHERE id=ANY(w);
 SELECT array_agg(i.entity_id) INTO ids FROM public.workflow_instances i JOIN public.approval_steps s ON s.id=i.current_step_id WHERE i.workflow_id=ANY(w) AND i.status='active' AND s.step_order=1;
 UPDATE public.workflow_instances SET status='cancelled' WHERE workflow_id=ANY(w) AND status='active' AND entity_id=ANY(ids);
 UPDATE public.applications SET workflow_id=NULL,current_step_id=NULL WHERE id=ANY(ids);
END $u$;

DO $c$ BEGIN IF (SELECT count(*) FROM reh_a)=0 OR EXISTS(SELECT a.id FROM public.applications a JOIN public.approval_steps s ON s.id=a.current_step_id WHERE a.workflow_id::text LIKE 'b7d20e00-%' AND s.step_order=1) OR EXISTS(SELECT 1 FROM public.applications a JOIN reh_a USING(id) WHERE a.workflow_id IS NOT NULL) OR (SELECT (SELECT md5(string_agg((to_jsonb(a)-ARRAY['workflow_id','current_step_id','updated_at'])::text,'' ORDER BY a.id)) FROM public.applications a)||(SELECT md5(string_agg(to_jsonb(p)::text,'' ORDER BY p.id)) FROM public.payments p)||(SELECT md5(string_agg(to_jsonb(s)::text,'' ORDER BY s.id)) FROM public.approval_steps s))<>(SELECT h FROM reh)
  OR EXISTS(SELECT 1 FROM public._resolve_application_workflow('x','00c4544b-1f9b-4495-b752-5d516623457f','6c4faa23-9cc6-41d3-9027-38b3345f76de',NULL,false,NULL,NULL) r WHERE r.workflow_id::text LIKE 'b7d20e00-%') THEN RAISE EXCEPTION 'undo incomplete'; END IF;
 UPDATE public.approval_workflows SET is_active=true WHERE id::text LIKE 'b7d20e00-%';
 PERFORM public.repair_application_workflow(id) FROM reh_a;
 IF (SELECT count(*) FROM (SELECT a.id FROM public.applications a JOIN public.approval_steps s ON s.id=a.current_step_id WHERE a.workflow_id::text LIKE 'b7d20e00-%' AND s.step_order=1) x)<>(SELECT count(*) FROM reh_a) OR (SELECT (SELECT md5(string_agg((to_jsonb(a)-ARRAY['workflow_id','current_step_id','updated_at'])::text,'' ORDER BY a.id)) FROM public.applications a)||(SELECT md5(string_agg(to_jsonb(p)::text,'' ORDER BY p.id)) FROM public.payments p)||(SELECT md5(string_agg(to_jsonb(s)::text,'' ORDER BY s.id)) FROM public.approval_steps s))<>(SELECT h FROM reh) THEN RAISE EXCEPTION 'switching back on changed something else'; END IF;
 RAISE EXCEPTION 'REHEARSAL PASSED - stopped on purpose'; END $c$;
