-- Fix 4 of 12 - Returns filing workflow: verification.
--
-- ============================================================================================
-- SECTION 0 - RUN BEFORE ACCEPTING: staff who would lose decisions under RET-11
-- READ-ONLY. Changes nothing. Can be run on its own against the app (copy this one statement).
-- Lists every staff account that holds returns review or approve permission but is NOT covered
-- by the shared regulatory scope rule for at least one institution that has return filings.
-- After Fix 4 these accounts are refused on review / amendment / extension decisions for the
-- institutions counted here. Super Administrators are never affected and are not listed.
-- An empty result means nobody loses a decision.
-- ============================================================================================
select p.email                                             as staff_account,
       a.action                                            as permission,
       count(*)                                            as institutions_out_of_scope,
       (select count(*) from public.return_filings f2
         where f2.entity_id = any(array_agg(e.entity_id))) as filings_affected,
       (array_agg(l.name order by l.name))[1:5]            as example_institutions
  from public.profiles p
 cross join (values ('review'), ('approve')) as a(action)
 cross join (select distinct f.entity_id from public.return_filings f) e
  left join public.licensees l on l.id = e.entity_id
 where public.sec_is_internal_user(p.id)
   and not public.has_external_role(p.id)
   and not public.is_super_admin(p.id)
   and public.has_permission(p.id, 'returns_management', a.action)
   and not public.regulatory_scope_allows(p.id, 'returns_management', a.action,
                                          null::uuid, null::uuid, null::uuid, e.entity_id, null::uuid)
 group by p.email, a.action
 order by p.email, a.action;

-- ============================================================================================
-- SECTION 1 - behaviour checks. ISOLATED DRAFT DATABASE ONLY. One transaction, ROLLED BACK.
-- Every record created below is synthetic. Nothing in this file is part of the migration.
-- Signed-in personas are set through the request claims auth.uid() reads.
-- ============================================================================================
\set ON_ERROR_STOP on
begin;
create temp table f4(n serial, step text, result text) on commit drop;
do $$
declare
  u_admin uuid := '00000000-0000-4000-8000-000000000001';
  u_prep uuid; u_prep2 uuid; u_sub uuid; u_view uuid; u_off uuid; u_pru uuid;
  today date := current_date;
  s1 uuid := 'f4000000-0000-4000-8000-000000000051';
  d1 uuid := 'f4000000-0000-4000-8000-0000000000d1';
  e1 uuid := 'f4000000-0000-4000-8000-00000000000e';
  l1 uuid := 'f4000000-0000-4000-8000-0000000000f1';
  ob uuid := 'f4000000-0000-4000-8000-0000000000a1';
  p1 uuid := 'f4000000-0000-4000-8000-0000000000b1';  -- due 60 days ago: the amended return
  p2 uuid := 'f4000000-0000-4000-8000-0000000000b2';  -- due in 20 days: extension request
  p3 uuid := 'f4000000-0000-4000-8000-0000000000b3';  -- due 40 days ago, never accepted: control
  m1 uuid; pru_scope uuid; all_scope uuid; asg_scope uuid;
  fil uuid; v1 uuid; v2 uuid; ev1 uuid; ev2 uuid; ev3 uuid; rq uuid; rq2 uuid; amd uuid; ext uuid;
  rc uuid; ra uuid; re uuid;
  j jsonb; t text; n int; n2 int; x record;
  procedure_note text;
begin
  select id into u_prep  from auth.users where email='qa-f4-preparer@qa.olras.invalid';
  select id into u_prep2 from auth.users where email='qa-f4-preparer2@qa.olras.invalid';
  select id into u_sub   from auth.users where email='qa-f4-submitter@qa.olras.invalid';
  select id into u_view  from auth.users where email='qa-f4-viewer@qa.olras.invalid';
  select id into u_off   from auth.users where email='qa-f1-officer@qa.olras.invalid';
  select id into u_pru   from auth.users where email='qa-f1-prudential@qa.olras.invalid';
  select id into m1 from regulatory_metrics order by code limit 1;
  select id into all_scope from sec_scope_types where key='all';
  select id into asg_scope from sec_scope_types where key='assigned';
  select rs.id into pru_scope from sec_role_scopes rs join sec_roles r on r.id=rs.role_id
    join sec_modules m on m.id=rs.module_id where r.name='Prudential Supervisor' and m.key='returns_management';

  ---------------- fixtures ----------------
  insert into sectors(id,name,regulator_id) values (s1,'QA-F4 Sector',(select id from regulators order by created_at limit 1));
  insert into licensees(id,name,sector_id) values (e1,'QA-F4 Institution',s1);
  insert into return_definitions(id,code,name,frequency,status,requires_declaration,due_days_after_period_end)
    values (d1,'QA-F4-Q','QA-F4 Quarterly Return','QUARTERLY','ACTIVE',false,30);
  begin
    insert into licenses(id,holder_id,license_type,sector_id,status,valid_from) values (l1,e1,'QA-F4',s1,'active',now()-interval '400 days');
  exception when others then
    insert into licenses(id,holder_id,license_type,sector_id,status,valid_from) values (l1,e1,'QA-F4',s1,'approved',now()-interval '400 days');
  end;
  insert into entity_reporting_obligations(id,entity_id,return_definition_id,origin,frequency,effective_from)
    values (ob,e1,d1,'AD_HOC','QUARTERLY','2025-01-01');
  insert into reporting_periods(id,entity_reporting_obligation_id,period_label,period_start,period_end,due_date,status,created_at) values
    (p1,ob,'QA-F4 P1','2025-01-01','2025-03-31', today-60,'OPEN', now()-interval '200 days'),
    (p2,ob,'QA-F4 P2','2025-04-01','2025-06-30', today+20,'OPEN', now()-interval '200 days'),
    (p3,ob,'QA-F4 P3','2025-07-01','2025-09-30', today-40,'OPEN', now()-interval '200 days');
  insert into entity_user_memberships(user_id,entity_id,membership_role_id,status,effective_from)
  select mm.uid, e1, r.id, 'APPROVED', now()-interval '1 day'
    from (values (u_prep,'PREPARER'),(u_prep2,'PREPARER'),(u_sub,'FILING_USER'),(u_view,'VIEWER')) mm(uid,k)
    join entity_membership_roles r on r.key=mm.k;
  -- licence entitlement: the synthetic institution users are linked to the synthetic institution
  update profiles set licensee_id=e1 where id in (u_prep,u_prep2,u_sub,u_view);

  perform set_config('request.jwt.claims', json_build_object('sub',u_prep,'role','authenticated')::text, true);
  insert into f4(step,result) values ('0 fixture check: preparer capabilities on the institution',
    format('prepare=%s submit=%s respond=%s entitlement=%s can_prepare_obligation=%s can_file_obligation=%s',
      entity_membership_capability(u_prep,e1,'prepare_filing'), entity_membership_capability(u_prep,e1,'returns.submit'),
      entity_membership_capability(u_prep,e1,'returns.respond'), returns_entitlement_ok(u_prep,e1),
      returns_can_prepare_obligation(ob), returns_can_file_obligation(ob)));

  ---------------- A. RET-08 preparer opens and attaches ----------------
  perform set_config('request.jwt.claims', json_build_object('sub',u_view,'role','authenticated')::text, true);
  begin j := returns_open_filing(p1); t := 'NOT REFUSED'; exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('A1 Viewer opens a return', t);

  perform set_config('request.jwt.claims', json_build_object('sub',u_prep,'role','authenticated')::text, true);
  begin j := returns_open_filing(p1); fil := (j->>'filing_id')::uuid; v1 := (j->>'version_id')::uuid; t := 'opened, version created';
  exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('A2 Preparer opens a return', t);
  begin ev1 := returns_attach_evidence(v1,'QA-F4 preparer one.pdf','qa-f4/one.pdf'); t := 'attached';
  exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('A3 Preparer attaches evidence', t);
  begin ev3 := returns_attach_evidence(v1,'QA-F4 preparer one second.pdf','qa-f4/three.pdf'); exception when others then null; end;

  perform set_config('request.jwt.claims', json_build_object('sub',u_prep2,'role','authenticated')::text, true);
  ev2 := returns_attach_evidence(v1,'QA-F4 preparer two.pdf','qa-f4/two.pdf');

  perform set_config('request.jwt.claims', json_build_object('sub',u_view,'role','authenticated')::text, true);
  begin perform returns_attach_evidence(v1,'QA-F4 viewer.pdf','qa-f4/v.pdf'); t := 'NOT REFUSED'; exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('A4 Viewer attaches evidence', t);
  begin perform returns_withdraw_evidence(ev1,'QA viewer withdraw'); t := 'NOT REFUSED'; exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('A5 Viewer withdraws evidence', t);

  perform set_config('request.jwt.claims', json_build_object('sub',u_prep,'role','authenticated')::text, true);
  begin perform returns_withdraw_evidence(ev2,'QA other user document'); t := 'NOT REFUSED'; exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('A6 Preparer withdraws ANOTHER user''s upload', t);
  begin perform returns_withdraw_evidence(ev1,'QA own document withdrawn'); t := 'withdrawn';
  exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  select t||format(' | record kept=%s withdrawn_by=preparer:%s audit entries=%s', count(*)::int=1, bool_and(withdrawn_by=u_prep),
    (select count(*) from audit_logs a where a.metadata->>'evidence_id'=ev1::text and a.user_id=u_prep
       and 'RETURN_EVIDENCE_WITHDRAWN' in (a.action, a.entity_type)))
    into t from return_filing_evidence where id=ev1;
  insert into f4(step,result) values ('A7 Preparer withdraws OWN upload', t);
  begin perform returns_submit_filing(v1,true); t := 'NOT REFUSED'; exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('A8 Preparer submits', t);
  begin perform returns_request_extension(p2, today+40, 'QA-F4 extension by preparer'); t := 'NOT REFUSED'; exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('A9 Preparer requests an extension', t);

  perform set_config('request.jwt.claims', json_build_object('sub',u_sub,'role','authenticated')::text, true);
  begin perform returns_withdraw_evidence(ev2,'QA submitter withdraws any'); t := 'withdrawn';
  exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('A10 Submitter withdraws another user''s upload on the open return', t);
  begin ext := returns_request_extension(p2, today+40, 'QA-F4 extension by submitter'); t := 'requested';
  exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('A11 Submitter requests an extension', t);
  begin j := returns_submit_filing(v1,true); t := 'submitted by the normal command';
  exception when others then
    t := 'normal submit command refused ('||sqlerrm||'); version sealed directly as a fixture';
    update return_filing_versions set status='SUBMITTED', submitted_at=now(), submitted_by=u_sub, is_immutable=true where id=v1;
    update return_filings set status='SUBMITTED', submitted_at=now() where id=fil;
  end;
  insert into f4(step,result) values ('A12 Submitter submits version 1', t);

  -- after submission nobody can withdraw
  for x in select q.uid, q.label from (values (u_prep,'Preparer (own upload)'),(u_sub,'Submitter'),(u_admin,'Super Administrator')) q(uid,label) loop
    perform set_config('request.jwt.claims', json_build_object('sub',x.uid,'role','authenticated')::text, true);
    begin perform returns_withdraw_evidence(ev3,'QA after submission'); t := 'NOT REFUSED'; exception when others then t := sqlstate||' '||sqlerrm; end;
    insert into f4(step,result) values ('A13 withdraw after submission: '||x.label, t);
  end loop;
  -- staff holding the upload-documents permission
  insert into sec_role_permissions(role_id, permission_id)
  select r.id, p.id from sec_roles r, sec_permissions p join sec_modules m on m.id=p.module_id
   where r.name='Returns Officer' and m.key='returns_management' and p.key='upload_documents'
  on conflict do nothing;
  perform set_config('request.jwt.claims', json_build_object('sub',u_off,'role','authenticated')::text, true);
  begin perform returns_withdraw_evidence(ev3,'QA after submission'); t := 'NOT REFUSED'; exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('A13 withdraw after submission: returns staff with upload-documents permission ('||has_permission(u_off,'returns_management','upload_documents')||')', t);

  ---------------- metric series: latest submitted when nothing is accepted ----------------
  delete from return_metric_values where return_filing_version_id=v1;
  insert into return_metric_values(return_filing_version_id,entity_id,regulatory_metric_id,reporting_period_id,value_numeric,availability,source_kind)
    values (v1,e1,m1,p1,10,'AVAILABLE','REPORTED');
  perform set_config('request.jwt.claims', json_build_object('sub',u_sub,'role','authenticated')::text, true);
  select format('rows=%s values=%s', count(*), string_agg(value_numeric::text, ',')) into t from returns_metric_series(e1) where period_label='QA-F4 P1';
  insert into f4(step,result) values ('C1 metric series, version 1 submitted (not yet accepted)', t);

  ---------------- D. RET-13 responding ----------------
  perform set_config('request.jwt.claims', json_build_object('sub',u_off,'role','authenticated')::text, true);
  rq := returns_raise_rfi(v1,'QA-F4 please explain the reported figure');
  rq2 := returns_raise_rfi(v1,'QA-F4 second information request');
  begin perform returns_respond_to_request(rq,'QA-F4 staff answering for the institution'); t := 'NOT REFUSED'; exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('D1 returns staff (create permission='||has_permission(u_off,'returns_management','create')||') responds', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_view,'role','authenticated')::text, true);
  begin perform returns_respond_to_request(rq,'QA-F4 viewer answering the request'); t := 'NOT REFUSED'; exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('D2 Viewer (no respond capability) responds', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_prep,'role','authenticated')::text, true);
  begin perform returns_respond_to_request(rq,'short'); t := 'NOT REFUSED'; exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('D3 response shorter than 10 characters', t);
  begin perform returns_respond_to_request(gen_random_uuid(),'QA-F4 response to nothing'); t := 'NOT REFUSED'; exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('D4 request that does not exist', t);
  begin perform returns_respond_to_request(rq,'QA-F4 the figure includes branch deposits'); t := 'accepted';
  exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  select t||format(' | status=%s responded_by=preparer:%s audit entries=%s', q.status, q.responded_by=u_prep,
    (select count(*) from audit_logs a where a.metadata->>'request_id'=rq::text and a.user_id=u_prep
       and 'RETURN_REQUEST_RESPONDED' in (a.action, a.entity_type)))
    into t from return_filing_requests q where q.id=rq;
  insert into f4(step,result) values ('D5 institution user with the respond capability answers an open information request', t);
  begin perform returns_respond_to_request(rq,'QA-F4 answering the same request again'); t := 'NOT REFUSED'; exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('D6 the same request again (no longer open)', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  begin perform returns_respond_to_request(rq2,'QA-F4 Super Administrator response'); t := 'accepted'; exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('D7 Super Administrator responds', t);
  insert into return_filing_requests(return_filing_id,return_filing_version_id,request_kind,message,status,created_by) values (fil,v1,'COMMENT','QA-F4 comment','OPEN',u_off) returning id into rc;
  insert into return_filing_requests(return_filing_id,return_filing_version_id,request_kind,message,status,created_by) values (fil,v1,'AMENDMENT','QA-F4 amendment fixture','OPEN',u_sub) returning id into ra;
  insert into return_filing_requests(return_filing_id,return_filing_version_id,request_kind,message,status,created_by) values (fil,v1,'EXTENSION','QA-F4 extension fixture','OPEN',u_sub) returning id into re;
  perform set_config('request.jwt.claims', json_build_object('sub',u_prep,'role','authenticated')::text, true);
  for x in select q.id, q.kind from (values (rc,'COMMENT'),(ra,'AMENDMENT'),(re,'EXTENSION')) q(id,kind) loop
    begin perform returns_respond_to_request(x.id,'QA-F4 answering a non-respondable request'); t := 'NOT REFUSED'; exception when others then t := sqlstate||' '||sqlerrm; end;
    select t||format(' | request left %s, response empty=%s', q.status, q.response_text is null) into t from return_filing_requests q where q.id=x.id;
    insert into f4(step,result) values ('D8 response to an open '||x.kind||' request', t);
  end loop;
  delete from return_filing_requests where id in (rc,ra,re);
  -- correction kind is exercised in B below

  ---------------- B. RET-11 regulatory scope ----------------
  insert into f4(step,result) values ('B0 scope rule for the synthetic institution',
    format('officer review=%s | prudential supervisor approve=%s',
      regulatory_scope_allows(u_off,'returns_management','review',null,null,null,e1,null),
      regulatory_scope_allows(u_pru,'returns_management','approve',null,null,null,e1,null)));
  perform set_config('request.jwt.claims', json_build_object('sub',u_off,'role','authenticated')::text, true);
  begin perform returns_review_filing(v1,'START_REVIEW'); t := 'NOT REFUSED'; exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('B1 officer with review permission, institution NOT assigned: start review', t);
  update licensees set regulator_officer_id=u_off where id=e1;
  begin perform returns_review_filing(v1,'START_REVIEW'); t := 'review started'; exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('B2 same officer after the institution is assigned to them', t);

  -- narrow the approver's scope to "assigned" (not assigned to this institution)
  update sec_role_scopes set scope_type_id=asg_scope where id=pru_scope;
  perform set_config('request.jwt.claims', json_build_object('sub',u_pru,'role','authenticated')::text, true);
  begin perform returns_review_filing(v1,'ACCEPT'); t := 'NOT REFUSED'; exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('B3 approver out of scope: accept', t);
  begin perform returns_review_filing(v1,'REJECT','QA-F4 out of scope rejection'); t := 'NOT REFUSED'; exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('B4 approver out of scope: reject', t);
  begin perform returns_decide_extension(ext,'GRANT','QA-F4 out of scope decision'); t := 'NOT REFUSED'; exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('B5 approver out of scope: extension decision', t);
  update sec_role_scopes set scope_type_id=all_scope where id=pru_scope;
  begin j := returns_decide_extension(ext,'GRANT','QA-F4 in scope decision'); t := j::text; exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('B6 approver in scope: extension decision', t);
  begin j := returns_review_filing(v1,'ACCEPT'); t := 'accepted'; exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('B7 approver in scope: accept version 1', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  insert into f4(step,result) values ('B8 Super Administrator passes the scope rule',
    regulatory_scope_allows(u_admin,'returns_management','approve',null,null,null,e1,null)::text);

  ---------------- C. RET-12 amendment ----------------
  -- control: period 3, draft filing never accepted, 40 days late
  insert into return_filings(id,filing_reference,entity_id,entity_reporting_obligation_id,reporting_period_id,return_definition_id,status,current_version_number)
    values (gen_random_uuid(),'QA-F4-CONTROL',e1,ob,p3,d1,'DRAFT',1);

  perform set_config('request.jwt.claims', json_build_object('sub',u_prep,'role','authenticated')::text, true);
  begin perform returns_request_amendment(fil,'QA-F4 amendment by preparer'); t := 'NOT REFUSED'; exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('C2 Preparer requests an amendment', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_sub,'role','authenticated')::text, true);
  begin amd := returns_request_amendment(fil,'QA-F4 amendment by submitter'); t := 'requested'; exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('C3 Submitter requests an amendment', t);

  update sec_role_scopes set scope_type_id=asg_scope where id=pru_scope;
  perform set_config('request.jwt.claims', json_build_object('sub',u_pru,'role','authenticated')::text, true);
  begin perform returns_decide_amendment(amd,'APPROVE','QA-F4 out of scope decision'); t := 'NOT REFUSED'; exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('B9 approver out of scope: amendment decision', t);
  update sec_role_scopes set scope_type_id=all_scope where id=pru_scope;
  begin j := returns_decide_amendment(amd,'APPROVE','QA-F4 in scope decision'); v2 := (j->>'new_version_id')::uuid; t := 'approved, version 2 created';
  exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('B10 approver in scope: amendment decision', t);

  select format('filing status=%s, accepted version kept=%s, due %s days ago', f.status, f.accepted_version_id=v1, today-(select due_date from reporting_periods where id=p1))
    into t from return_filings f where f.id=fil;
  insert into f4(step,result) values ('C4 amendment in preparation', t);

  -- overdue readers while the amendment is being prepared
  perform set_config('request.jwt.claims', '', true);
  j := returns_overdue_sweep(null);
  insert into f4(step,result) values ('C5 overdue check run', j::text);
  insert into f4(step,result) values ('C5 overdue stages recorded',
    format('amended period P1=%s (expected 0) | control period P3 never accepted=%s (expected more than 0)',
      (select count(*) from return_overdue_events where reporting_period_id=p1),
      (select count(*) from return_overdue_events where reporting_period_id=p3)));
  insert into f4(step,result) values ('C6 escalations for the amended period',
    (select count(*)::text from prudential_escalations where related_id=p1));

  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  insert into f4(step,result) values ('C7 filing queue flag',
    format('P1 amended is_overdue=%s | P3 control is_overdue=%s',
      (select is_overdue from v_return_filing_workflow_state where filing_id=fil),
      (select is_overdue from v_return_filing_workflow_state where reporting_period_id=p3)));
  insert into f4(step,result) values ('C8 institution calendar',
    (select string_agg(period_label||' overdue='||is_overdue, ' | ' order by period_label) from returns_entity_calendar(e1)));
  insert into f4(step,result) values ('C9 legacy filing queue',
    (select string_agg(period_label||' overdue='||is_overdue, ' | ' order by period_label) from returns_filing_queue(null,e1,50)));
  insert into f4(step,result) values ('C10 institution summary overdue count (P3 only expected)',
    (returns_entity_summary(e1)->>'overdue_count'));
  begin
    select count(*) into n from v_return_filing_workflow_state where is_overdue;
    select count(*) into n2 from v_return_filing_workflow_state where is_overdue and entity_id=e1;
    insert into f4(step,result) values ('C11 same number everywhere (all institutions)',
      format('filing queue overdue=%s | supervisory dashboard counter=%s', n, sup_dashboard_summary()->'returns'->>'overdue'));
    insert into f4(step,result) values ('C12 same number everywhere (this institution)',
      format('filing queue overdue=%s | institution supervisory panel counter=%s', n2, sup_entity_supervisory_state(e1)->'returns'->>'filings_overdue'));
  exception when others then
    insert into f4(step,result) values ('C11/C12 dashboard counters', 'COULD NOT RUN: '||sqlstate||' '||sqlerrm);
  end;

  -- version 2 submitted, then accepted
  perform set_config('request.jwt.claims', json_build_object('sub',u_sub,'role','authenticated')::text, true);
  begin perform returns_submit_filing(v2,true); t := 'submitted by the normal command';
  exception when others then
    t := 'normal submit command refused ('||sqlerrm||'); version sealed directly as a fixture';
    update return_filing_versions set status='SUBMITTED', submitted_at=now(), submitted_by=u_sub, is_immutable=true where id=v2;
    update return_filings set status='SUBMITTED', submitted_at=now() where id=fil;
  end;
  insert into f4(step,result) values ('C13 Submitter submits version 2', t);
  delete from return_metric_values where return_filing_version_id=v2;
  insert into return_metric_values(return_filing_version_id,entity_id,regulatory_metric_id,reporting_period_id,value_numeric,availability,source_kind)
    values (v2,e1,m1,p1,20,'AVAILABLE','REPORTED');
  select format('rows=%s values=%s (version 1 accepted=10, version 2 submitted=20)', count(*), string_agg(value_numeric::text, ',')) into t from returns_metric_series(e1) where period_label='QA-F4 P1';
  insert into f4(step,result) values ('C14 metric series while version 2 is under review', t);

  perform set_config('request.jwt.claims', json_build_object('sub',u_pru,'role','authenticated')::text, true);
  begin perform returns_review_filing(v2,'ACCEPT'); t := 'accepted'; exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('C15 approver accepts version 2', t);
  insert into f4(step,result) values ('C16 versions after acceptance',
    (select string_agg('v'||version_number||'='||status, ' | ' order by version_number) from return_filing_versions where return_filing_id=fil)
    || format(' | ACCEPTED count=%s | filing points at v2=%s | v1 acceptance record kept=%s',
       (select count(*) from return_filing_versions where return_filing_id=fil and status='ACCEPTED'),
       (select accepted_version_id=v2 from return_filings where id=fil),
       (select accepted_at is not null and accepted_by is not null and is_immutable from return_filing_versions where id=v1)));
  insert into f4(step,result) values ('C17 audit entry names the superseded version',
    (select (a.metadata->'superseded_version_ids' ? v1::text)::text from audit_logs a
      where a.metadata->>'version_id'=v2::text and a.metadata ? 'superseded_version_ids' limit 1));
  perform set_config('request.jwt.claims', json_build_object('sub',u_sub,'role','authenticated')::text, true);
  select format('rows=%s values=%s', count(*), string_agg(value_numeric::text, ',')) into t from returns_metric_series(e1) where period_label='QA-F4 P1';
  insert into f4(step,result) values ('C18 metric series after version 2 is accepted', t);

  -- correction request is respondable
  perform set_config('request.jwt.claims', '', true);
  insert into return_filing_requests(return_filing_id,return_filing_version_id,request_kind,message,status,created_by) values (fil,v2,'CORRECTION','QA-F4 correction fixture','OPEN',u_off) returning id into rc;
  perform set_config('request.jwt.claims', json_build_object('sub',u_sub,'role','authenticated')::text, true);
  begin perform returns_respond_to_request(rc,'QA-F4 correction acknowledged'); t := 'accepted'; exception when others then t := 'REFUSED '||sqlstate||' '||sqlerrm; end;
  insert into f4(step,result) values ('D9 response to an open CORRECTION request', t);

  ---------------- E. grants ----------------
  perform set_config('request.jwt.claims', '', true);
  insert into f4(step,result) values ('E1 scope helper not callable from the browser',
    format('authenticated=%s anon=%s service_role=%s',
      has_function_privilege('authenticated','public.returns_staff_scope_require(text,uuid,uuid)','execute'),
      has_function_privilege('anon','public.returns_staff_scope_require(text,uuid,uuid)','execute'),
      has_function_privilege('service_role','public.returns_staff_scope_require(text,uuid,uuid)','execute')));
end $$;
select n, step, result from f4 order by n;
rollback;
