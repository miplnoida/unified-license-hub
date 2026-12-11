-- Fix 7 of 12 - Prudential actions, plans and stress events: verification.
--
-- ============================================================================================
-- SECTION 0 - RUN BEFORE ACCEPTING. READ-ONLY. Changes nothing.
-- Each statement can be run on its own against the app.
-- ============================================================================================
-- 0a. STAFF WHO LOSE "ACCEPT". Active staff who today can review an institution's response to a
--     supervisory action (prudential workflow_action, edit or manage_remediation) but do NOT hold
--     prudential_supervision.manage_remediation. After Fix 7 they can still reject a response but
--     can no longer accept it or close an action. Super Administrators are not affected.
select p.id as user_id, p.full_name, p.email,
       public.has_permission(p.id, 'prudential_supervision', 'workflow_action') as has_workflow_action,
       public.has_permission(p.id, 'prudential_supervision', 'edit')            as has_edit
  from public.profiles p
 where (public.has_permission(p.id, 'prudential_supervision', 'workflow_action')
        or public.has_permission(p.id, 'prudential_supervision', 'edit'))
   and not public.has_permission(p.id, 'prudential_supervision', 'manage_remediation')
   and not public.is_super_admin(p.id)
 order by p.full_name;

-- 0b. Stress events marked by the previous automatic step with no supervisor acknowledgement.
--     After Fix 7 these show as "Not acknowledged" with the Acknowledge button and the note
--     "Marked automatically by the previous system; no supervisor review recorded."
--     (Run after accepting; before accepting use the commented variant below.)
-- select count(*) as auto_marked_events from public.prudential_stress_events where notified;
select count(*) as auto_marked_without_supervisor_record
  from public.prudential_stress_events
 where notified and acknowledged_at is null;

-- 0c. Reminders the FIRST daily run will send: one per action already overdue and not awaiting
--     review, for the highest stage it has reached (counted in the regulator time zone).
select case when d >= 30 then 30 when d >= 14 then 14 when d >= 7 then 7 else 1 end as reminder_stage,
       count(*) as actions
  from (select public.returns_local_today() - a.due_date as d
          from public.prudential_actions a
         where a.due_date is not null and a.due_date < public.returns_local_today()
           and a.status not in ('completed', 'waived', 'cancelled', 'awaiting_review')
           and coalesce(a.review_status, '') <> 'awaiting_review') s
 group by 1 order by 1;

-- 0d. Values actually stored for plan-linked examinations and assessments, with counts.
--     Finished examination stages: closed, cancelled. Finished assessment statuses: approved,
--     closed, superseded. Anything else (including a value not listed in the plan) blocks completion.
select 'examination stage' as kind, coalesce(e.stage, '(none)') as value, count(*) as records
  from public.examinations e where e.plan_id is not null group by 2
union all
select 'assessment status', coalesce(a.status, '(none)'), count(*)
  from public.supervisory_plan_assessment l join public.supervisory_assessment a on a.id = l.assessment_id group by 2
 order by 1, 2;

-- 0e. Active plans (not AML/CFT) that could not be completed today because work is still open.
select p.reference, p.domain_code,
       (select count(*) from public.examinations e
         where e.plan_id = p.id and coalesce(e.stage, '') not in ('closed', 'cancelled')) as open_examinations,
       (select count(*) from public.supervisory_plan_assessment l
          join public.supervisory_assessment a on a.id = l.assessment_id
         where l.plan_id = p.id and coalesce(a.status, '') not in ('approved', 'closed', 'superseded')) as open_assessments
  from public.supervisory_plan p
 where p.status = 'ACTIVE' and coalesce(p.domain_code, '') <> 'AML_CFT'
   and (exists (select 1 from public.examinations e
                 where e.plan_id = p.id and coalesce(e.stage, '') not in ('closed', 'cancelled'))
        or exists (select 1 from public.supervisory_plan_assessment l
                     join public.supervisory_assessment a on a.id = l.assessment_id
                    where l.plan_id = p.id and coalesce(a.status, '') not in ('approved', 'closed', 'superseded')))
 order by p.reference;

-- 0g. Roles that can read supervisory actions (prudential view). In the draft no institution role
--     holds it, so "My supervisory actions" lists nothing for institution users (follow-up PRU-37).
select r.name as role_with_prudential_view
  from public.sec_role_permissions rp
  join public.sec_roles r on r.id = rp.role_id
  join public.sec_permissions p on p.id = rp.permission_id
  join public.sec_modules m on m.id = p.module_id
 where m.key = 'prudential_supervision' and p.key = 'view'
 order by 1;

-- 0h. Whether signed-in users hold direct write privileges on the two tables. Where this shows
--     true, the new write guards are what refuses the write; where false, the grant already does.
select t as table_name,
       has_table_privilege('authenticated', 'public.' || t, 'insert') as can_insert,
       has_table_privilege('authenticated', 'public.' || t, 'update') as can_update,
       has_table_privilege('authenticated', 'public.' || t, 'delete') as can_delete
  from unnest(array['prudential_actions', 'prudential_stress_events']) t;

-- 0f. AFTER ACCEPTING: the one daily job and what it runs (expect the two sweeps, then the reminders).
select jobname, schedule, active, command from cron.job where jobname = 'prudential-action-status-daily';

-- ============================================================================================
-- SECTION 1 - behaviour checks. ISOLATED DRAFT DATABASE ONLY. One transaction, ROLLED BACK.
-- Uses the committed synthetic Fix 1 fixtures (QA-F1 Institution A, QA-F1 personas).
-- Extra permissions, links and records are created inside the transaction and rolled back.
-- Signed-in personas are set through the request claims auth.uid() reads.
-- ============================================================================================
\set ON_ERROR_STOP on
begin;
create temp table f7(n serial, step text, result text) on commit drop;
do $$
declare
  u_admin uuid := '00000000-0000-4000-8000-000000000001';
  u_iss uuid; u_b uuid; u_rev uuid; u_ent uuid;
  ea uuid := 'f1000000-0000-4000-8000-00000000000a';
  fa uuid := 'f1000000-0000-4000-8000-0000000000a4';
  m_pru uuid; all_scope uuid; asg_scope uuid; b_scope uuid;
  a1 uuid; a2 uuid; a3 uuid; a4 uuid; a5 uuid; doc uuid;
  pl uuid; pl_aml uuid; ex uuid; ex2 uuid; asm uuid;
  ind uuid; ev1 uuid; ev2 uuid; ev3 uuid;
  act public.prudential_actions; se public.prudential_stress_events;
  j jsonb; t text; n int; q0 int; x record; today date := public.returns_local_today();
begin
  select id into u_iss from auth.users where email='qa-f1-prudential@qa.olras.invalid';   -- issuer: Prudential Supervisor
  select id into u_b   from auth.users where email='qa-f1-officer@qa.olras.invalid';      -- second officer
  select id into u_rev from auth.users where email='qa-f1-viewonly@qa.olras.invalid';     -- reviewer without manage_remediation
  select id into u_ent from auth.users where email='qa-f1-entity-a@qa.olras.invalid';     -- institution user
  select id into m_pru from sec_modules where key='prudential_supervision';
  select id into all_scope from sec_scope_types where key='all';
  select id into asg_scope from sec_scope_types where key='assigned';

  ---------------- personas (rolled back) ----------------
  -- second officer: full prudential remediation rights, scope "all"
  insert into sec_role_permissions(role_id, permission_id)
  select r.id, p.id from sec_roles r, sec_permissions p
   where r.name='Returns Officer' and p.module_id=m_pru
     and p.key in ('view','edit','workflow_action','manage_remediation','initiate_supervisory_action')
  on conflict do nothing;
  insert into sec_role_scopes(role_id, module_id, scope_type_id)
  select r.id, m_pru, all_scope from sec_roles r where r.name='Returns Officer'
  returning id into b_scope;
  -- reviewer: view + workflow_action only (no edit, no manage_remediation)
  insert into sec_role_permissions(role_id, permission_id)
  select r.id, p.id from sec_roles r, sec_permissions p
   where r.name='Read Only' and p.module_id=m_pru and p.key in ('view','workflow_action')
  on conflict do nothing;
  insert into sec_role_scopes(role_id, module_id, scope_type_id)
  select r.id, m_pru, all_scope from sec_roles r where r.name='Read Only';
  -- institution user linked to QA-F1 Institution A
  insert into entity_user_access(user_id, entity_id, access_type)
  values (u_ent, ea, (select enumlabel from pg_enum where enumtypid=(select atttypid from pg_attribute
            where attrelid='public.entity_user_access'::regclass and attname='access_type') order by enumsortorder limit 1)::text::public.entity_access_type);

  insert into f7(step,result) values ('P0 personas',
    format('issuer mr=%s | officer B mr=%s scope=%s | reviewer wa=%s mr=%s edit=%s | institution user linked=%s',
      has_permission(u_iss,'prudential_supervision','manage_remediation'),
      has_permission(u_b,'prudential_supervision','manage_remediation'),
      user_scope_for(u_b,'prudential_supervision','manage_remediation')->>'scope',
      has_permission(u_rev,'prudential_supervision','workflow_action'),
      has_permission(u_rev,'prudential_supervision','manage_remediation'),
      has_permission(u_rev,'prudential_supervision','edit'),
      (select count(*) from entity_user_access where user_id=u_ent and entity_id=ea)));

  ---------------- A. PRU-11 one closure rule ----------------
  perform set_config('request.jwt.claims', json_build_object('sub',u_iss,'role','authenticated')::text, true);
  act := prudential_action_issue(ea,'remediation_plan','QA-F7 action one','QA-F7 action issued by the supervisor, no evidence needed','medium',current_date+30);
  a1 := act.id;
  j := close_prudential_action(a1,'completed','QA-F7 issuer tries to complete');
  insert into f7(step,result) values ('A1 issuer completes own action (close routine)', j::text);
  begin perform prudential_action_update(a1, '{"status":"waived"}'::jsonb, 'QA-F7 issuer tries to waive'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f7(step,result) values ('A2 issuer waives own action (update routine)', t);
  begin perform prudential_action_update(a1, '{"status":"completed"}'::jsonb, 'QA-F7 issuer tries to complete'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f7(step,result) values ('A3 issuer completes own action (update routine)', t);
  j := close_prudential_action(a1,'cancelled','QA-F7 issued by mistake');
  insert into f7(step,result) values ('A4 issuer cancels before any response or evidence', j::text);
  insert into f7(step,result) values ('A5 cancellation audit record (who, reason)',
    (select format('%s row(s), by issuer=%s, reason=%s', count(*), bool_and(user_id=u_iss), max(metadata->>'justification'))
       from audit_logs where entity_id=a1::text and action='prudential_action_cancelled'));
  insert into f7(step,result) values ('A6 cancellation in the action history',
    (select string_agg(event_type||':'||coalesce(reason,'-'), ' | ' order by created_at)
       from prudential_action_events where action_id=a1 and to_status='cancelled'));

  perform set_config('request.jwt.claims', json_build_object('sub',u_b,'role','authenticated')::text, true);
  j := close_prudential_action(a1,'completed','QA-F7 close a cancelled action');
  insert into f7(step,result) values ('A7 another officer completes a cancelled action (close routine)', j::text);
  begin perform prudential_action_update(a1, '{"status":"completed"}'::jsonb, 'QA-F7 close a cancelled action'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f7(step,result) values ('A8 another officer completes a cancelled action (update routine)', t);

  -- action two: the institution responds
  perform set_config('request.jwt.claims', json_build_object('sub',u_iss,'role','authenticated')::text, true);
  act := prudential_action_issue(ea,'remediation_plan','QA-F7 action two','QA-F7 action the institution responds to','medium',current_date+30);
  a2 := act.id;
  perform set_config('request.jwt.claims', json_build_object('sub',u_ent,'role','authenticated')::text, true);
  j := submit_prudential_action_response(a2,'QA-F7 institution response');
  insert into f7(step,result) values ('A9 institution responds (routine works with the write guard)',
    (j - 'response_id')::text||' status='||(select status from prudential_actions where id=a2));
  perform set_config('request.jwt.claims', json_build_object('sub',u_iss,'role','authenticated')::text, true);
  j := close_prudential_action(a2,'cancelled','QA-F7 issuer cancels after response');
  insert into f7(step,result) values ('A10 issuer cancels after the institution responded', j::text);
  j := review_prudential_action_response(a2,'accepted','QA-F7 issuer accepts');
  insert into f7(step,result) values ('A11 issuer accepts the response (accept completes the action)', j::text);
  perform set_config('request.jwt.claims', json_build_object('sub',u_rev,'role','authenticated')::text, true);
  j := review_prudential_action_response(a2,'accepted','QA-F7 reviewer accepts');
  insert into f7(step,result) values ('A12 reviewer without manage_remediation accepts', j::text);
  j := close_prudential_action(a2,'waived','QA-F7 reviewer waives');
  insert into f7(step,result) values ('A13 reviewer without manage_remediation waives', j::text);
  -- officer B out of scope
  update sec_role_scopes set scope_type_id=asg_scope where id=b_scope;
  perform set_config('request.jwt.claims', json_build_object('sub',u_b,'role','authenticated')::text, true);
  j := review_prudential_action_response(a2,'accepted','QA-F7 out of scope accept');
  insert into f7(step,result) values ('A14 officer out of scope accepts', j::text);
  j := review_prudential_action_response(a2,'rejected','QA-F7 out of scope reject');
  insert into f7(step,result) values ('A15 officer out of scope rejects', j::text);
  j := close_prudential_action(a2,'cancelled','QA-F7 out of scope cancel');
  insert into f7(step,result) values ('A16 officer out of scope cancels (close routine)', j::text);
  begin perform prudential_action_update(a2, '{"status":"cancelled"}'::jsonb, 'QA-F7 out of scope cancel'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f7(step,result) values ('A17 officer out of scope cancels (update routine)', t);
  update sec_role_scopes set scope_type_id=all_scope where id=b_scope;
  j := review_prudential_action_response(a2,'accepted','QA-F7 officer B accepts');
  insert into f7(step,result) values ('A18 another officer in scope accepts', j::text||' closed_by is officer B='||(select (closed_by=u_b)::text from prudential_actions where id=a2));
  j := review_prudential_action_response(a2,'rejected','QA-F7 review again');
  insert into f7(step,result) values ('A19 review of an action already closed', j::text);

  -- action three: evidence required; an evidence file is stored but no response submitted
  perform set_config('request.jwt.claims', json_build_object('sub',u_iss,'role','authenticated')::text, true);
  act := prudential_action_issue(ea,'remediation_plan','QA-F7 action three','QA-F7 action that requires evidence','high',current_date+30,null,'manual',null,true);
  a3 := act.id;
  insert into document_groups(entity_type, entity_id, document_type, owner_id, display_name)
  values ('prudential_action', a3::text, 'remediation_evidence', u_ent, 'QA-F7 evidence.pdf') returning id into doc;
  j := close_prudential_action(a3,'cancelled','QA-F7 issuer cancels after evidence file');
  insert into f7(step,result) values ('A20 issuer cancels after an evidence file only (no response submitted)', j::text);
  perform set_config('request.jwt.claims', json_build_object('sub',u_b,'role','authenticated')::text, true);
  j := close_prudential_action(a3,'completed','QA-F7 complete without accepted evidence');
  insert into f7(step,result) values ('A21 complete without accepted evidence (close routine)', j::text);
  begin perform prudential_action_update(a3, '{"status":"completed"}'::jsonb, 'QA-F7 complete without accepted evidence'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f7(step,result) values ('A22 complete without accepted evidence (update routine)', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  j := close_prudential_action(a3,'completed','QA-F7 super admin without evidence');
  insert into f7(step,result) values ('A23 Super Administrator completes without accepted evidence', j::text);
  perform set_config('request.jwt.claims', json_build_object('sub',u_b,'role','authenticated')::text, true);
  j := close_prudential_action(a3,'cancelled','QA-F7 another officer cancels');
  insert into f7(step,result) values ('A24 another officer cancels after evidence exists', j::text);

  -- action four: evidence required; rejected response does not count, a later accepted one does
  perform set_config('request.jwt.claims', json_build_object('sub',u_iss,'role','authenticated')::text, true);
  act := prudential_action_issue(ea,'remediation_plan','QA-F7 action four','QA-F7 evidence action with two responses','high',current_date+30,null,'manual',null,true);
  a4 := act.id;
  perform set_config('request.jwt.claims', json_build_object('sub',u_ent,'role','authenticated')::text, true);
  j := submit_prudential_action_response(a4,'QA-F7 first response', array[doc]);
  perform set_config('request.jwt.claims', json_build_object('sub',u_b,'role','authenticated')::text, true);
  j := review_prudential_action_response(a4,'rejected','QA-F7 evidence is incomplete');
  insert into f7(step,result) values ('A25 officer rejects the response', j::text);
  j := close_prudential_action(a4,'completed','QA-F7 complete after a rejected response');
  insert into f7(step,result) values ('A26 complete after the latest response was rejected', j::text);
  j := review_prudential_action_response(a4,'accepted','QA-F7 accept an already reviewed response');
  insert into f7(step,result) values ('A27 accept when no response is waiting for review', j::text);
  perform set_config('request.jwt.claims', json_build_object('sub',u_ent,'role','authenticated')::text, true);
  j := submit_prudential_action_response(a4,'QA-F7 second response', array[doc]);
  perform set_config('request.jwt.claims', json_build_object('sub',u_b,'role','authenticated')::text, true);
  j := review_prudential_action_response(a4,'accepted','QA-F7 evidence accepted');
  insert into f7(step,result) values ('A28 another officer accepts the new response', j::text);

  -- Super Administrator exception to the issuer rule
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  act := prudential_action_issue(ea,'remediation_plan','QA-F7 action five','QA-F7 action issued by the Super Administrator','low',current_date+30);
  a5 := act.id;
  j := close_prudential_action(a5,'completed','QA-F7 super admin completes own');
  insert into f7(step,result) values ('A29 Super Administrator completes an action they issued', j::text);
  perform set_config('request.jwt.claims', '', true);

  ---------------- B. PRU-25 plan completion ----------------
  insert into supervisory_plan(reference,title,factual_basis,objective,status,domain_code,entity_ids,created_by)
  values ('QA-F7-PLAN','QA-F7 prudential plan','QA-F7 synthetic basis','QA-F7 objective','ACTIVE','PRUDENTIAL',array[ea],u_iss) returning id into pl;
  insert into supervisory_plan(reference,title,factual_basis,objective,status,domain_code,entity_ids,created_by)
  values ('QA-F7-PLAN-AML','QA-F7 AML plan','QA-F7 synthetic basis','QA-F7 objective','ACTIVE','AML_CFT',array[ea],u_iss) returning id into pl_aml;
  insert into examinations(reference,entity_id,title,stage,plan_id,origin_provenance) values ('QA-F7-EX1',ea,'QA-F7 examination','fieldwork',pl,'GOVERNED') returning id into ex;
  insert into examinations(reference,entity_id,title,stage,plan_id,origin_provenance) values ('QA-F7-EX2',ea,'QA-F7 AML-plan examination','fieldwork',pl_aml,'GOVERNED') returning id into ex2;
  insert into supervisory_assessment(reference,entity_id,domain_code,status) values ('QA-F7-ASM',ea,'PRUDENTIAL','draft') returning id into asm;
  insert into supervisory_plan_assessment(plan_id,assessment_id,created_by) values (pl,asm,u_iss);

  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  begin perform supervisory_plan_lifecycle(pl,'COMPLETED','QA-F7 complete with open work'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f7(step,result) values ('B1 complete: examination at fieldwork, assessment draft', t);
  begin perform supervisory_plan_decision(pl,'complete','QA-F7 complete with open work'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f7(step,result) values ('B2 same through the decision command the screen uses', t);
  update examinations set stage='remediation' where id=ex;
  update supervisory_assessment set status='reviewed' where id=asm;
  begin perform supervisory_plan_lifecycle(pl,'COMPLETED','QA-F7 complete with open work'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f7(step,result) values ('B3 complete: examination at remediation, assessment reviewed', t);
  update examinations set stage='closed' where id=ex;
  begin perform supervisory_plan_lifecycle(pl,'COMPLETED','QA-F7 complete with open assessment'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f7(step,result) values ('B4 complete: examination closed, assessment still reviewed', t);
  update supervisory_assessment set status='approved' where id=asm;
  begin j := supervisory_plan_lifecycle(pl,'COMPLETED','QA-F7 all work finished'); t := (j - 'id')::text;
  exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f7(step,result) values ('B5 complete: examination closed, assessment approved', t);
  begin j := supervisory_plan_lifecycle(pl_aml,'COMPLETED','QA-F7 AML plan unchanged'); t := (j - 'id')::text;
  exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f7(step,result) values ('B6 AML/CFT plan with an open examination: behaviour unchanged', t);
  -- cancelling stays allowed with open work
  insert into supervisory_plan(reference,title,factual_basis,objective,status,domain_code,entity_ids,created_by)
  values ('QA-F7-PLAN-C','QA-F7 plan to cancel','QA-F7 synthetic basis','QA-F7 objective','ACTIVE','PRUDENTIAL',array[ea],u_iss) returning id into pl;
  insert into examinations(reference,entity_id,title,stage,plan_id,origin_provenance) values ('QA-F7-EX3',ea,'QA-F7 examination three','planned',pl,'GOVERNED');
  begin j := supervisory_plan_lifecycle(pl,'CANCELLED','QA-F7 cancel with open work'); t := (j - 'id')::text;
  exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f7(step,result) values ('B7 cancel a plan with an open examination: unchanged', t);
  perform set_config('request.jwt.claims', '', true);

  ---------------- C. PRU-27 staged reminders ----------------
  -- clear earlier QA actions out of the way of the count (they are due in the future: not overdue)
  select count(*) into q0 from notification_event_queue where event_key='prudential_action_overdue';
  for x in select * from (values
      ('R00', 0, 'open', 'not_required'), ('R01', 1, 'overdue', 'not_required'), ('R02', 2, 'overdue', 'not_required'),
      ('R07', 7, 'overdue', 'not_required'), ('R09', 9, 'breached', 'not_required'), ('R14', 14, 'breached', 'not_required'),
      ('R30', 30, 'breached', 'not_required'), ('R31', 31, 'breached', 'not_required'),
      ('R07-review', 7, 'awaiting_review', 'awaiting_review'), ('R40-closed', 40, 'completed', 'not_required')
    ) v(label, days, status, review_status)
  loop
    insert into prudential_actions(entity_id, source_type, action_type, title, status, review_status, due_date, created_by)
    values (ea, 'manual', 'remediation_plan', 'QA-F7 '||x.label, x.status, x.review_status, today - x.days, u_iss);
  end loop;
  -- earlier stages already sent, to show "highest not yet sent" and "never a lower stage"
  insert into prudential_action_reminders(action_id, due_date, stage, days_late)
  select id, due_date, 7, 7 from prudential_actions where title='QA-F7 R14';
  insert into prudential_action_reminders(action_id, due_date, stage, days_late)
  select id, due_date, 30, 30 from prudential_actions where title='QA-F7 R31';

  n := notify_overdue_prudential_actions();
  insert into f7(step,result) values ('C1 first run: reminders sent',
    n::text||' sent; queued notices +'||((select count(*) from notification_event_queue where event_key='prudential_action_overdue') - q0)::text);
  insert into f7(step,result) values ('C2 stage sent per action in this run (days late -> stage)',
    (select string_agg(replace(a.title,'QA-F7 ','')||':'||coalesce(
              (select string_agg(m.stage::text, '+' order by m.stage) from prudential_action_reminders m
                where m.action_id=a.id and m.sent_at >= transaction_timestamp() and m.days_late = today - a.due_date
                  and not (a.title in ('QA-F7 R14') and m.stage=7) and not (a.title='QA-F7 R31')), 'none'), ', ' order by a.due_date desc, a.title)
       from prudential_actions a where a.title like 'QA-F7 R%'));
  insert into f7(step,result) values ('C3 notice keys (stage and due date, one per action)',
    (select count(*)::text||' key(s), all distinct='||(count(*)=count(distinct idempotency_key))::text||', sample='||min(split_part(idempotency_key,'#',4))
       from notification_event_queue where event_key='prudential_action_overdue'
        and entity_id in (select id from prudential_actions where title like 'QA-F7 R%')));
  n := notify_overdue_prudential_actions();
  insert into f7(step,result) values ('C4 second run the same day', n::text||' sent');
  -- the response under review is decided and the action reopened: its stage is sent on the next run
  update prudential_actions set status='in_progress', review_status='rejected' where title='QA-F7 R07-review';
  n := notify_overdue_prudential_actions();
  insert into f7(step,result) values ('C5 after the awaiting-review action is reopened', n::text||' sent, stage '||
    (select string_agg(m.stage::text, ',') from prudential_action_reminders m join prudential_actions a on a.id=m.action_id where a.title='QA-F7 R07-review'));
  -- a changed due date starts the stages again
  update prudential_actions set due_date = today - 1 where title='QA-F7 R30';
  n := notify_overdue_prudential_actions();
  insert into f7(step,result) values ('C6 after the due date of the 30-day action is moved to yesterday', n::text||' sent; stages kept for that action: '||
    (select string_agg(m.due_date::text||'/d'||m.stage, ', ' order by m.stage desc) from prudential_action_reminders m join prudential_actions a on a.id=m.action_id where a.title='QA-F7 R30'));
  insert into f7(step,result) values ('C7 day counting uses the regulator time zone',
    format('zone=%s local today=%s (database date=%s)', returns_local_time_zone(), today, current_date));

  ---------------- D. PRU-23 stress events ----------------
  insert into prudential_stress_indicators(metric_key,label,threshold_value,direction,severity)
  values ('CAPITAL_ADEQUACY_RATIO','QA-F7 capital stress',8,'lt','high') returning id into ind;
  insert into prudential_stress_indicators(metric_key,label,threshold_value,direction,severity,is_active)
  values ('LIQUIDITY_RATIO','QA-F7 legacy stress',20,'lt','medium',false) returning id into ev3;
  insert into prudential_stress_events(indicator_id, entity_id, observed_value, notified)
  values (ev3, ea, 12, true) returning id into ev2;                       -- marked by the previous automatic step
  perform set_config('request.jwt.claims', json_build_object('sub',u_iss,'role','authenticated')::text, true);
  begin j := evaluate_stress_indicators_for_filing(fa);
    ev1 := (j->'new_events'->0->>'event_id')::uuid;
    t := format('%s new event(s)', jsonb_array_length(j->'new_events'));
  exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f7(step,result) values ('D1 Evaluate stress (routine works with the write guard)', t);
  insert into f7(step,result) values ('D2 the new event stays unacknowledged',
    (select format('notified=%s acknowledged_at=%s acknowledged_by=%s', notified, coalesce(acknowledged_at::text,'null'), coalesce(acknowledged_by::text,'null'))
       from prudential_stress_events where id=ev1));
  perform set_config('request.jwt.claims', json_build_object('sub',u_rev,'role','authenticated')::text, true);
  begin perform prudential_stress_event_acknowledge(ev1); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f7(step,result) values ('D3 acknowledge with view rights only', t);
  update sec_role_scopes set scope_type_id=asg_scope where id=b_scope;
  perform set_config('request.jwt.claims', json_build_object('sub',u_b,'role','authenticated')::text, true);
  begin perform prudential_stress_event_acknowledge(ev1); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f7(step,result) values ('D4 acknowledge with edit rights but outside scope', t);
  update sec_role_scopes set scope_type_id=all_scope where id=b_scope;
  begin se := prudential_stress_event_acknowledge(ev1);
    t := format('acknowledged_by is officer B=%s acknowledged_at set=%s notified=%s', se.acknowledged_by=u_b, se.acknowledged_at is not null, se.notified);
  exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f7(step,result) values ('D5 acknowledge with edit rights in scope', t);
  begin perform prudential_stress_event_acknowledge(ev1); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f7(step,result) values ('D6 acknowledge the same event again', t);
  begin se := prudential_stress_event_acknowledge(ev2);
    t := format('acknowledged_by is officer B=%s acknowledged_at set=%s old flag unchanged=%s', se.acknowledged_by=u_b, se.acknowledged_at is not null, se.notified);
  exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f7(step,result) values ('D7 acknowledge an event marked by the previous automatic step', t);
  begin perform prudential_stress_event_acknowledge(ev2); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f7(step,result) values ('D8 acknowledge that event again', t);
  insert into f7(step,result) values ('D9 audit records for the acknowledgements',
    (select count(*)::text||' row(s), all by officer B='||bool_and(user_id=u_b)::text from audit_logs
      where action='prudential_stress_event_acknowledged' and entity_id in (ev1::text,ev2::text)));
  insert into f7(step,result) values ('D10a names for an officer with view rights but no access to this institution''s events',
    (select count(*)::text||' row(s)' from prudential_stress_event_acknowledgers(ea)));
  update licensees set regulator_officer_id=u_iss where id=ea;   -- the supervisor is assigned to the institution
  perform set_config('request.jwt.claims', json_build_object('sub',u_iss,'role','authenticated')::text, true);
  insert into f7(step,result) values ('D10 name shown to staff who can read the institution''s events',
    (select count(*)::text||' row(s), name present='||coalesce(bool_and(acknowledged_by_name is not null and acknowledged_by_name<>'')::text,'-')
            ||', events readable='||(select can_read_prudential_entity(u_iss, ea))::text
       from prudential_stress_event_acknowledgers(ea)));
  perform set_config('request.jwt.claims', json_build_object('sub',(select id from auth.users where email='qa-f4-viewer@qa.olras.invalid'),'role','authenticated')::text, true);
  insert into f7(step,result) values ('D11 names for a user who cannot read the institution',
    (select count(*)::text||' row(s)' from prudential_stress_event_acknowledgers(ea)));
  perform set_config('request.jwt.claims', '', true);

  ---------------- E. grants and objects ----------------
  insert into f7(step,result) values ('E1 internal routines: signed-in / signed-out / service role',
    format('close_check %s/%s/%s | reminders %s/%s/%s | overdue sweep %s | breach sweep %s',
      has_function_privilege('authenticated','public.prudential_action_close_check(uuid,text,uuid,boolean)','execute'),
      has_function_privilege('anon','public.prudential_action_close_check(uuid,text,uuid,boolean)','execute'),
      has_function_privilege('service_role','public.prudential_action_close_check(uuid,text,uuid,boolean)','execute'),
      has_function_privilege('authenticated','public.notify_overdue_prudential_actions()','execute'),
      has_function_privilege('anon','public.notify_overdue_prudential_actions()','execute'),
      has_function_privilege('service_role','public.notify_overdue_prudential_actions()','execute'),
      has_function_privilege('authenticated','public.mark_prudential_actions_overdue()','execute'),
      has_function_privilege('authenticated','public.mark_prudential_actions_breached()','execute')));
  insert into f7(step,result) values ('E2 commands the screens call stay available to signed-in users',
    format('close=%s review=%s update=%s respond=%s acknowledge=%s names=%s(anon %s)',
      has_function_privilege('authenticated','public.close_prudential_action(uuid,text,text)','execute'),
      has_function_privilege('authenticated','public.review_prudential_action_response(uuid,text,text)','execute'),
      has_function_privilege('authenticated','public.prudential_action_update(uuid,jsonb,text)','execute'),
      has_function_privilege('authenticated','public.submit_prudential_action_response(uuid,text,uuid[])','execute'),
      has_function_privilege('authenticated','public.prudential_stress_event_acknowledge(uuid)','execute'),
      has_function_privilege('authenticated','public.prudential_stress_event_acknowledgers(uuid)','execute'),
      has_function_privilege('anon','public.prudential_stress_event_acknowledgers(uuid)','execute')));
  insert into f7(step,result) values ('E3 reminder list: no access from the app',
    format('authenticated select=%s insert=%s | anon select=%s | row security=%s | rules=%s',
      has_table_privilege('authenticated','public.prudential_action_reminders','select'),
      has_table_privilege('authenticated','public.prudential_action_reminders','insert'),
      has_table_privilege('anon','public.prudential_action_reminders','select'),
      (select relrowsecurity from pg_class where oid='public.prudential_action_reminders'::regclass),
      (select count(*) from pg_policy where polrelid='public.prudential_action_reminders'::regclass)));
  insert into f7(step,result) values ('E4 write guards installed',
    (select string_agg(c.relname||'.'||tgname, ', ' order by 1) from pg_trigger t join pg_class c on c.oid=t.tgrelid
      where tgname in ('trg_prudential_actions_client_write_guard','trg_prudential_stress_events_client_write_guard')));
end $$;
select n, step, result from f7 order by n;
rollback;
