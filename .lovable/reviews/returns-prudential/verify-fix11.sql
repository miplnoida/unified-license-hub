-- Fix 11 of 12 - PFMI assessments (PRU-24): verification.
--
-- ============================================================================================
-- SECTION 0 - RUN BEFORE ACCEPTING. READ-ONLY. Changes nothing.
-- Each statement can be run on its own against the app.
-- ============================================================================================
-- 0a. STATUS VALUES IN USE. Anything other than in_progress / completed / pending_approval would
--     no longer be changeable by the routines (the new status rule is added NOT VALID, so such rows
--     stay as they are but cannot be updated until corrected).
select status, count(*) as assessments from public.pfmi_assessments group by status order by status;

-- 0b. ASSESSMENTS IN PROGRESS. After Fix 11 "Complete" on these submits for approval instead.
select a.reference, o.operator_name, a.assessment_year, a.started_at,
       (select count(*) from public.pfmi_assessment_principles p where p.assessment_id = a.id) as principles,
       (select count(*) from public.pfmi_assessment_principles p where p.assessment_id = a.id and p.regulatory_score is not null) as rated
  from public.pfmi_assessments a join public.payment_system_operators o on o.id = a.operator_id
 where a.status = 'in_progress' order by a.started_at;

-- 0c. OPERATORS NOT LINKED TO A LICENSED INSTITUTION. Approvals for these open no supervisory action.
select o.reference, o.operator_name, o.operator_type, o.entity_id,
       (o.entity_id is not null and not exists (select 1 from public.licensees l where l.id = o.entity_id)) as link_points_nowhere
  from public.payment_system_operators o
 where o.entity_id is null or not exists (select 1 from public.licensees l where l.id = o.entity_id)
 order by o.operator_name;

-- 0d. OPERATORS WHOSE COMPLIANCE LEVEL DIFFERS FROM THEIR LATEST COMPLETED ASSESSMENT (set by hand
--     or left over). Not changed by Fix 11; from now on only an approval changes the level.
select o.reference, o.operator_name, o.pfmi_compliance_level as level_on_operator, o.last_pfmi_assessment_date,
       la.reference as latest_completed, la.overall_rating as latest_completed_rating, la.completed_at
  from public.payment_system_operators o
  left join lateral (select a.* from public.pfmi_assessments a
                      where a.operator_id = o.id and a.status = 'completed'
                      order by a.completed_at desc nulls last limit 1) la on true
 where o.pfmi_compliance_level is distinct from la.overall_rating
 order by o.operator_name;

-- 0e. STAFF WHO CAN COMPLETE TODAY BUT CANNOT APPROVE AFTER FIX 11 (they will only be able to submit).
select u.email,
       public.has_permission(u.id, 'prudential_supervision', 'edit') as edit,
       public.has_permission(u.id, 'prudential_supervision', 'workflow_action') as workflow_action
  from auth.users u
 where (public.can_act_on_payment_oversight(u.id, 'edit') or public.can_act_on_payment_oversight(u.id, 'workflow_action'))
   and not public.can_act_on_payment_oversight(u.id, 'approve')
 order by u.email;

-- 0f. STAFF WHO CAN APPROVE OR RETURN AFTER FIX 11, and through which right. At least two different
--     people are needed for any assessment to be approved.
select u.email, public.is_super_admin(u.id) as super_administrator,
       public.sec_has_permission(u.id, 'prudential_supervision', 'manage_payment_oversight') as manage_payment_oversight,
       public.sec_has_permission(u.id, 'prudential_supervision', 'approve') as approve
  from auth.users u
 where public.can_act_on_payment_oversight(u.id, 'approve')
 order by u.email;

-- 0g. DOES A "prudential_supervision.approve" PERMISSION EXIST? The server rule names it; if this
--     returns no row, only "manage payment oversight" holders and Super Administrators can approve.
select m.key as module, p.key as permission
  from public.sec_permissions p join public.sec_modules m on m.id = p.module_id
 where m.key = 'prudential_supervision' and p.key = 'approve';

-- 0h. OPEN SUPERVISORY ACTIONS ALREADY PAST THEIR DUE DATE. Unchanged by Fix 11; listed because a
--     later change of their due date now needs a reason and a date that is not in the past.
select a.action_reference, a.status, a.due_date, a.source_type
  from public.prudential_actions a
 where a.status not in ('completed', 'waived', 'cancelled') and a.due_date < current_date
 order by a.due_date;

-- ============================================================================================
-- SECTION 1 - ISOLATED DRAFT ONLY. One transaction, rolled back. Needs the QA-F1 personas and the
-- Fix 11 fixtures (fix-11-fixtures.sql). Signed-in people are simulated through the request
-- claims; direct table writes as a signed-in user are tested over the API (see the browser/access
-- evidence), because this session cannot take the signed-in database role.
-- ============================================================================================
begin;
create temp table f11(n serial, step text, result text) on commit drop;
do $$
declare
  u_admin uuid := '00000000-0000-4000-8000-000000000001';
  u_a uuid; u_b uuid; u_view uuid;
  ea uuid := 'f1000000-0000-4000-8000-00000000000a';
  op_l uuid := 'fb000000-0000-4000-8000-000000000001';   -- linked to QA-F1 Institution A
  op_u uuid := 'fb000000-0000-4000-8000-0000000000f2';   -- not linked (created here)
  today date := public.returns_local_today();
  a1 uuid; a2 uuid; j jsonb; t text; act public.prudential_actions; x uuid; y uuid; n int;
begin
  select id into u_a    from auth.users where email='qa-f1-prudential@qa.olras.invalid';  -- assessor (edit + manage payment oversight)
  select id into u_b    from auth.users where email='qa-f1-officer@qa.olras.invalid';     -- second officer (manage payment oversight)
  select id into u_view from auth.users where email='qa-f1-viewonly@qa.olras.invalid';    -- view only
  insert into payment_system_operators(id, reference, operator_name, operator_type, license_status)
  values (op_u, 'PSO-2026-9102', 'QA-F11 Unlinked Operator', 'msb', 'active');
  insert into f11(step,result) values ('P0 personas',
    format('assessor edit=%s approve-rule=%s | second officer approve-rule=%s | view-only approve-rule=%s edit-rule=%s | regulator today=%s',
      can_act_on_payment_oversight(u_a,'edit'), can_act_on_payment_oversight(u_a,'approve'),
      can_act_on_payment_oversight(u_b,'approve'), can_act_on_payment_oversight(u_view,'approve'),
      can_act_on_payment_oversight(u_view,'edit'), today));

  ---------------- A. Submit for approval ----------------
  perform set_config('request.jwt.claims', json_build_object('sub',u_a,'role','authenticated')::text, true);
  j := pfmi_start_assessment(op_l, 2026); a1 := (j->>'assessment_id')::uuid;
  insert into f11(step,result) values ('A1 assessor starts an assessment for the linked operator',
    format('%s | principles=%s', j->>'reference', (select count(*) from pfmi_assessment_principles where assessment_id=a1)));
  begin perform pfmi_complete_assessment(a1, 'QA-F11 summary'); t := 'NOT REFUSED';
  exception when others then t := sqlerrm; end;
  insert into f11(step,result) values ('A2 submit with unrated principles', t);
  -- the second officer rates principle 17 first; the assessor later overwrites it, so the second
  -- officer is a rater only in the audit record
  perform set_config('request.jwt.claims', json_build_object('sub',u_b,'role','authenticated')::text, true);
  perform pfmi_save_principle(a1, 17, null, 'observed', 'QA-F11 first rating by the second officer');
  perform set_config('request.jwt.claims', json_build_object('sub',u_a,'role','authenticated')::text, true);
  perform pfmi_save_principle(a1, 1, 'observed', 'observed', 'QA-F11 legal basis is sound');
  perform pfmi_save_principle(a1, 2, 'observed', 'partly_observed', 'QA-F11 board oversight of risk is incomplete');
  perform pfmi_save_principle(a1, 3, 'observed', 'not_observed', null);
  perform pfmi_save_principle(a1, 17, null, 'broadly_observed', 'QA-F11 operational risk overwritten by the assessor');
  insert into f11(step,result) values ('A3 everyone involved (starter, raters incl. audit-only rater)',
    (select string_agg((select email from auth.users u where u.id = i), ', ' order by 1) from unnest(pfmi_assessment_involved(a1)) i));
  j := pfmi_complete_assessment(a1, 'QA-F11 summary');
  insert into f11(step,result) values ('A4 "Complete" submits for approval',
    (select format('returned status=%s proposed=%s | stored status=%s overall_rating=%s submitted_by=%s | operator level=%s last date=%s',
        j->>'status', j->>'overall_rating', a.status, coalesce(a.overall_rating,'(none)'),
        (select email from auth.users u where u.id=a.submitted_by),
        coalesce(o.pfmi_compliance_level,'(none)'), coalesce(o.last_pfmi_assessment_date::text,'(none)'))
       from pfmi_assessments a join payment_system_operators o on o.id=a.operator_id where a.id=a1));
  begin perform pfmi_save_principle(a1, 1, null, 'not_observed', 'QA-F11 change while pending'); t := 'NOT REFUSED';
  exception when others then t := sqlerrm; end;
  insert into f11(step,result) values ('A5 rating changed while pending approval', t);
  begin perform pfmi_complete_assessment(a1); t := 'NOT REFUSED';
  exception when others then t := sqlerrm; end;
  insert into f11(step,result) values ('A6 submitted a second time', t);
  begin perform pfmi_start_assessment(op_l, 2026); t := 'NOT REFUSED';
  exception when others then t := sqlerrm; end;
  insert into f11(step,result) values ('A7 second assessment started while one is pending', t);

  ---------------- B. A different officer ----------------
  begin perform pfmi_approve_assessment(a1); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f11(step,result) values ('B1 assessor (starter, rater, submitter) approves', t);
  begin perform pfmi_return_assessment(a1, 'QA-F11 assessor returns own work'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f11(step,result) values ('B2 assessor returns own work', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_b,'role','authenticated')::text, true);
  begin perform pfmi_approve_assessment(a1); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f11(step,result) values ('B3 officer whose rating was later overwritten (audit-only rater) approves', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_view,'role','authenticated')::text, true);
  begin perform pfmi_approve_assessment(a1); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f11(step,result) values ('B4 view-only officer approves', t);
  begin perform pfmi_return_assessment(a1, 'QA-F11 view-only officer returns'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f11(step,result) values ('B5 view-only officer returns', t);
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  begin perform pfmi_approve_assessment(a1); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f11(step,result) values ('B6 nobody signed in approves', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  begin perform pfmi_return_assessment(a1, 'too short'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f11(step,result) values ('B7 return with a short reason', t);
  begin perform pfmi_return_assessment(a1, null); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f11(step,result) values ('B8 return with no reason', t);
  perform pfmi_return_assessment(a1, 'QA-F11 principle 3 needs a narrative before approval');
  insert into f11(step,result) values ('B9 another officer returns with a reason',
    (select format('status=%s returned_by=%s reason=%s | operator level=%s | actions opened=%s',
        a.status, (select email from auth.users u where u.id=a.returned_by), a.return_reason,
        coalesce(o.pfmi_compliance_level,'(none)'),
        (select count(*) from prudential_actions where source_type='pfmi_assessment'))
       from pfmi_assessments a join payment_system_operators o on o.id=a.operator_id where a.id=a1));
  perform set_config('request.jwt.claims', json_build_object('sub',u_a,'role','authenticated')::text, true);
  perform pfmi_save_principle(a1, 3, null, 'not_observed', 'QA-F11 no risk framework is documented');
  j := pfmi_complete_assessment(a1);
  insert into f11(step,result) values ('B10 assessor corrects and resubmits', j->>'status');

  ---------------- C. Approval ----------------
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  j := pfmi_approve_assessment(a1);
  insert into f11(step,result) values ('C1 another officer approves',
    (select format('status=%s overall=%s approved_by=%s completed_by same=%s | operator level=%s last date is regulator today=%s | opened=%s not opened=%s',
        a.status, a.overall_rating, (select email from auth.users u where u.id=a.approved_by), a.completed_by = a.approved_by,
        o.pfmi_compliance_level, o.last_pfmi_assessment_date = today, j->>'followups_opened', j->>'followups_not_opened')
       from pfmi_assessments a join payment_system_operators o on o.id=a.operator_id where a.id=a1));
  for act in select pa.* from prudential_actions pa join pfmi_assessment_principles p on p.id = pa.source_id
              where pa.source_type='pfmi_assessment' and p.assessment_id=a1 order by p.principle_number loop
    insert into f11(step,result) values ('C2 follow-up action',
      format('%s | %s | severity=%s | due in %s days | institution is A=%s | issued by=%s | status=%s | evidence required=%s | reference set=%s | linked from principle=%s | description=%s',
        act.title, act.action_type, act.severity, act.due_date - today, act.entity_id = ea,
        (select email from auth.users u where u.id=act.created_by), act.status, act.evidence_required,
        act.action_reference like 'PA-%',
        (select followup_note from pfmi_assessment_principles p where p.followup_action_id = act.id),
        act.description));
  end loop;
  insert into f11(step,result) values ('C3 principles without a follow-up (observed / broadly observed)',
    (select format('%s principle(s), with an action=%s', count(*), count(followup_action_id))
       from pfmi_assessment_principles where assessment_id=a1 and regulatory_score in ('observed','broadly_observed')));
  insert into f11(step,result) values ('C4 same issue steps: audit, created event, history',
    (select format('issue audit entries=%s | action "created" events=%s | assessment events=%s',
        (select count(*) from audit_logs l join prudential_actions pa on pa.id::text = l.entity_id
          where l.action='prudential_action_issued' and pa.source_type='pfmi_assessment'),
        (select count(*) from prudential_action_events e join prudential_actions pa on pa.id = e.action_id
          where e.event_type='created' and pa.source_type='pfmi_assessment'),
        (select string_agg(event_type, ' > ' order by created_at, id) from payment_oversight_events where assessment_id=a1))));
  begin perform pfmi_approve_assessment(a1); t := 'NOT REFUSED';
  exception when others then t := sqlerrm; end;
  insert into f11(step,result) values ('C5 approved a second time', t);
  begin perform pfmi_return_assessment(a1, 'QA-F11 return after approval'); t := 'NOT REFUSED';
  exception when others then t := sqlerrm; end;
  insert into f11(step,result) values ('C6 returned after approval', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_a,'role','authenticated')::text, true);
  begin perform pfmi_save_principle(a1, 1, null, 'not_observed', 'QA-F11 change after approval'); t := 'NOT REFUSED';
  exception when others then t := sqlerrm; end;
  insert into f11(step,result) values ('C7 rating changed after approval', t);
  begin perform pfmi_complete_assessment(a1); t := 'NOT REFUSED';
  exception when others then t := sqlerrm; end;
  insert into f11(step,result) values ('C8 completed assessment submitted again', t);
  begin perform prudential_action_issue(ea, 'remediation_plan', 'QA-F11 hand-made PFMI action', 'QA-F11 hand-made PFMI follow-up action', 'medium', today + 10, null, 'pfmi_assessment', gen_random_uuid()); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f11(step,result) values ('C9 PFMI follow-up issued by hand', t);
  act := prudential_action_issue(ea, 'information_request', 'QA-F11 ordinary action', 'QA-F11 ordinary manual action description', 'low', today - 5);
  x := act.id;
  insert into f11(step,result) values ('C10 ordinary action issue unchanged',
    format('status=%s source=%s reference set=%s issued by assessor=%s audit=%s', act.status, act.source_type,
      act.action_reference like 'PA-%', act.created_by = u_a,
      (select count(*) from audit_logs where entity_id = act.id::text and action='prudential_action_issued')));
  begin perform prudential_action_issue(ea, 'information_request', 'QA-F11 short', 'short'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f11(step,result) values ('C11 ordinary issue with a short description (existing rule)', t);

  ---------------- D. Operator not linked to a licensed institution ----------------
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  j := pfmi_start_assessment(op_u, 2026); a2 := (j->>'assessment_id')::uuid;
  perform set_config('request.jwt.claims', json_build_object('sub',u_a,'role','authenticated')::text, true);
  perform pfmi_save_principle(a2, 1, null, 'observed', null);
  perform pfmi_save_principle(a2, 2, null, 'partly_observed', 'QA-F11 unlinked operator governance gap');
  perform pfmi_save_principle(a2, 3, null, 'not_applicable', null);
  perform pfmi_save_principle(a2, 17, null, 'observed', null);
  perform pfmi_complete_assessment(a2, 'QA-F11 unlinked operator summary');
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  begin perform pfmi_approve_assessment(a2); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f11(step,result) values ('D1 Super Administrator who started the assessment approves (no exemption)', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_b,'role','authenticated')::text, true);
  j := pfmi_approve_assessment(a2);
  insert into f11(step,result) values ('D2 another officer approves the unlinked operator''s assessment',
    (select format('status=%s overall=%s | linked=%s opened=%s not opened=%s | principle 2 note=%s | actions for it=%s | operator level=%s | events=%s',
        a.status, a.overall_rating, j->>'linked_institution', j->>'followups_opened', j->>'followups_not_opened',
        (select followup_note from pfmi_assessment_principles p where p.assessment_id=a2 and p.principle_number=2),
        (select count(*) from prudential_actions pa join pfmi_assessment_principles p on p.id=pa.source_id where p.assessment_id=a2),
        o.pfmi_compliance_level,
        (select string_agg(event_type, ' > ' order by created_at, id) from payment_oversight_events where assessment_id=a2))
       from pfmi_assessments a join payment_system_operators o on o.id=a.operator_id where a.id=a2));

  ---------------- E. Due date change rule ----------------
  select pa.id into y from prudential_actions pa join pfmi_assessment_principles p on p.id=pa.source_id
   where p.assessment_id=a1 and p.principle_number=2;
  perform set_config('request.jwt.claims', json_build_object('sub',u_a,'role','authenticated')::text, true);
  act := prudential_action_update(y, jsonb_build_object('due_date', today + 90, 'progress_percent', 10));
  insert into f11(step,result) values ('E1 patch repeating the stored due date, no reason', format('accepted | due in %s days progress=%s', act.due_date - today, act.progress_percent));
  begin perform prudential_action_update(y, jsonb_build_object('due_date', today + 120)); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f11(step,result) values ('E2 due date changed with no reason', t);
  begin perform prudential_action_update(y, jsonb_build_object('due_date', today + 120), 'short'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f11(step,result) values ('E3 due date changed with a short reason', t);
  begin perform prudential_action_update(y, jsonb_build_object('due_date', today - 1), 'QA-F11 move the due date to yesterday'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f11(step,result) values ('E4 due date changed to a past date', t);
  act := prudential_action_update(y, jsonb_build_object('due_date', today), 'QA-F11 bring the due date forward to today');
  insert into f11(step,result) values ('E5 due date changed to today with a reason', format('accepted | due in %s days', act.due_date - today));
  act := prudential_action_update(y, jsonb_build_object('due_date', today + 120), 'QA-F11 extension agreed with the operator');
  insert into f11(step,result) values ('E6 due date changed to a later date with a reason',
    format('accepted | due in %s days | audit reason=%s', act.due_date - today,
      (select string_agg(metadata->>'justification', ' / ') from audit_logs where entity_id=y::text and action='prudential_action_updated' and metadata->>'justification' like '%extension%')));
  -- an ordinary action already overdue (issued above with a due date five days ago)
  act := prudential_action_update(x, jsonb_build_object('status', 'in_progress'));
  insert into f11(step,result) values ('E7 status-only patch on an overdue action, no reason', format('accepted | status=%s due %s days ago', act.status, today - act.due_date));
  act := prudential_action_update(x, jsonb_build_object('due_date', today - 5, 'progress_percent', 50));
  insert into f11(step,result) values ('E8 overdue action patched with its unchanged past due date, no reason', format('accepted | progress=%s', act.progress_percent));
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  begin
    act := prudential_action_update(x, jsonb_build_object('status', 'completed', 'due_date', today - 5), 'QA-F11 closing an overdue action unchanged');
    t := format('accepted | status=%s due date unchanged=%s closed_by is another officer=%s', act.status, act.due_date = today - 5, act.closed_by = u_admin);
  exception when others then t := 'NOT ACCEPTED: '||sqlstate||' '||sqlerrm; end;
  insert into f11(step,result) values ('E9 closing an overdue action while sending its unchanged due date', t);

  ---------------- F. Routines only ----------------
  insert into f11(step,result) values ('F1 write rules left on the two PFMI tables',
    (select format('assessments: %s | principle ratings: %s',
       coalesce((select string_agg(polname||'('||polcmd::text||')', ',') from pg_policy where polrelid='public.pfmi_assessments'::regclass and polcmd <> 'r'),'none'),
       coalesce((select string_agg(polname||'('||polcmd::text||')', ',') from pg_policy where polrelid='public.pfmi_assessment_principles'::regclass and polcmd <> 'r'),'none'))));
  insert into f11(step,result) values ('F2 write guards in place',
    (select string_agg(tgrelid::regclass||': '||tgname, ' | ' order by 1) from pg_trigger
      where tgname in ('trg_pfmi_assessments_client_write_guard','trg_pfmi_ap_client_write_guard','trg_pso_pfmi_fields_guard')));
  insert into f11(step,result) values ('F3 internal routines callable by a signed-in user',
    format('issue_internal=%s involved=%s overall=%s | approve=%s return=%s (anon approve=%s)',
      has_function_privilege('authenticated','public.prudential_action_issue_internal(uuid,text,text,text,text,date,uuid,text,uuid,boolean,text,timestamptz,integer,uuid)','execute'),
      has_function_privilege('authenticated','public.pfmi_assessment_involved(uuid)','execute'),
      has_function_privilege('authenticated','public.pfmi_assessment_overall(uuid)','execute'),
      has_function_privilege('authenticated','public.pfmi_approve_assessment(uuid)','execute'),
      has_function_privilege('authenticated','public.pfmi_return_assessment(uuid,text)','execute'),
      has_function_privilege('anon','public.pfmi_approve_assessment(uuid)','execute')));
  insert into f11(step,result) values ('F4 one action per principle (unique rule)',
    (select indexdef from pg_indexes where indexname='prudential_actions_pfmi_source_uq'));
end $$;
select n, step, result from f11 order by n;
rollback;
