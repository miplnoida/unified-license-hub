-- Approved by the owner 26 December 2026. Two new-licence approval workflows, each a copy of the approved Real Estate Licence
-- Approval Workflow (stages, actions, remarks and target hours); then the four submitted applications enter theirs at stage 1.
-- Fit & Proper and fee rules for these sectors are deliberately not declared here: final approval stays refused until they are.
DO $p$
DECLARE src constant uuid:='ca9bbe0a-6d29-40b4-891b-861a214070c2'; w record; a record; n int; st record; nid uuid; r jsonb; before jsonb;
BEGIN
 -- a database set up from scratch has none of this configuration
 IF NOT EXISTS(SELECT 1 FROM public.approval_workflows WHERE id=src) AND NOT EXISTS(SELECT 1 FROM public.sectors WHERE id IN('580485b1-c837-453e-8c70-d0a8b578dd6e','6c4faa23-9cc6-41d3-9027-38b3345f76de')) THEN RETURN; END IF;
 IF (SELECT count(*) FROM public.approval_steps WHERE workflow_id=src)<>2 THEN RAISE EXCEPTION 'the reference workflow has changed; review the proposal again'; END IF;
 FOR w IN SELECT * FROM (VALUES
  ('b7d20e00-0000-4000-8000-000000000001'::uuid,'Education & Training Licence Approval Workflow','Licence applications in the Education & Training sector: officer review, then final approval.','074dbd46-12dd-43da-9076-8a335d88b9cf'::uuid,'580485b1-c837-453e-8c70-d0a8b578dd6e'::uuid),
  ('b7d20e00-0000-4000-8000-000000000002'::uuid,'AI Investment Licence Approval Workflow','Licence applications in the AI Investment sector: officer review, then final approval.','00c4544b-1f9b-4495-b752-5d516623457f'::uuid,'6c4faa23-9cc6-41d3-9027-38b3345f76de'::uuid)) v(id,name,description,reg,sec) LOOP
  IF NOT EXISTS(SELECT 1 FROM public.sectors WHERE id=w.sec AND regulator_id=w.reg) THEN RAISE EXCEPTION '% no longer belongs to that regulator',w.name; END IF;
  IF EXISTS(SELECT 1 FROM public.approval_workflows WHERE is_active AND regulator_id=w.reg AND entity_type IN('pre_application','application') AND (sector_id=w.sec OR sector_id IS NULL)) THEN RAISE EXCEPTION '% already has an approval workflow',w.name; END IF;
  INSERT INTO public.approval_workflows(id,name,description,license_type,entity_type,is_active,regulator_id,sector_id) VALUES(w.id,w.name,w.description,'general','pre_application',true,w.reg,w.sec);
  FOR st IN SELECT * FROM public.approval_steps WHERE workflow_id=src ORDER BY step_order LOOP
   nid:=gen_random_uuid();
   INSERT INTO public.approval_steps SELECT (jsonb_populate_record(NULL::public.approval_steps,to_jsonb(st)||jsonb_build_object('id',nid,'workflow_id',w.id,'created_at',now()))).*;
   INSERT INTO public.approval_step_actions SELECT (jsonb_populate_record(NULL::public.approval_step_actions,to_jsonb(x)||jsonb_build_object('id',gen_random_uuid(),'step_id',nid,'created_at',now(),'updated_at',now()))).* FROM public.approval_step_actions x WHERE x.step_id=st.id;
  END LOOP;
  INSERT INTO public.audit_logs(user_id,action,entity_type,entity_id,new_value) VALUES(NULL,'workflow.created_with_owner_approval','approval_workflows',w.id::text,jsonb_build_object('name',w.name,'copied_from',src,'stages',(SELECT jsonb_agg(to_jsonb(x) ORDER BY x.step_order) FROM public.approval_steps x WHERE x.workflow_id=w.id)));
 END LOOP;
 -- Entry without resubmission: the existing attach routine; nothing the applicant filed or paid is touched.
 FOR a IN SELECT * FROM public.applications WHERE application_number IN('APP-2026-002027','APP-2026-002033','APP-2026-002041','APP-2026-002045') AND status='submitted' AND workflow_id IS NULL ORDER BY application_number LOOP
  before:=to_jsonb(a)-ARRAY['workflow_id','current_step_id','updated_at'];
  r:=public.repair_application_workflow(a.id);
  IF NOT COALESCE((r->>'ok')::boolean,false) OR r->>'workflow_id' NOT LIKE 'b7d20e00-%' THEN RAISE EXCEPTION '% did not enter its workflow: %',a.application_number,r; END IF;
  IF (SELECT to_jsonb(x)-ARRAY['workflow_id','current_step_id','updated_at'] FROM public.applications x WHERE x.id=a.id) IS DISTINCT FROM before THEN RAISE EXCEPTION '% changed beyond its workflow',a.application_number; END IF;
 END LOOP;
END $p$;
