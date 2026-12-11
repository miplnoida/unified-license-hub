-- Fix 3 of 12: verification, run in ONE ROLLED-BACK transaction on an ISOLATED DRAFT DATABASE ONLY.
-- All records created here are synthetic and are rolled back. Nothing in this file is part of the migration.
-- The session role is the sandbox role (a trusted, non-signed-in caller, like the scheduled job);
-- signed-in personas are set through the request claims auth.uid() reads.
\set ON_ERROR_STOP on
begin;
create temp table f3(n serial, step text, result text) on commit drop;
do $$
declare
  u_admin uuid := '00000000-0000-4000-8000-000000000001'; u_view uuid;
  today date := public.returns_local_today();
  s1 uuid := 'f3000000-0000-4000-8000-000000000051'; s2 uuid := 'f3000000-0000-4000-8000-000000000052';
  d1 uuid := 'f3000000-0000-4000-8000-0000000000d1'; d2 uuid := 'f3000000-0000-4000-8000-0000000000d2'; d3 uuid := 'f3000000-0000-4000-8000-0000000000d3';
  r1 uuid := 'f3000000-0000-4000-8000-0000000000e1'; r2 uuid := 'f3000000-0000-4000-8000-0000000000e2'; r3 uuid := 'f3000000-0000-4000-8000-0000000000e3';
  ec uuid := 'f3000000-0000-4000-8000-00000000000c'; ed uuid := 'f3000000-0000-4000-8000-00000000000d'; ee uuid := 'f3000000-0000-4000-8000-00000000000e';
  l1 uuid := 'f3000000-0000-4000-8000-0000000000f1'; l2 uuid := 'f3000000-0000-4000-8000-0000000000f2'; l3 uuid := 'f3000000-0000-4000-8000-0000000000f3';
  ob uuid := 'f3000000-0000-4000-8000-0000000000a1';  -- stage-test obligation (institution E)
  p1 uuid := 'f3000000-0000-4000-8000-0000000000b1'; p7 uuid := 'f3000000-0000-4000-8000-0000000000b7';
  p30 uuid := 'f3000000-0000-4000-8000-0000000000b3'; p45 uuid := 'f3000000-0000-4000-8000-0000000000b4';
  pbf uuid := 'f3000000-0000-4000-8000-0000000000b5'; pex uuid := 'f3000000-0000-4000-8000-0000000000b6';
  psub uuid := 'f3000000-0000-4000-8000-0000000000b8'; psoon uuid := 'f3000000-0000-4000-8000-0000000000b9';
  psoon2 uuid := 'f3000000-0000-4000-8000-0000000000ba'; psch uuid := 'f3000000-0000-4000-8000-0000000000bb';
  f30 uuid := 'f3000000-0000-4000-8000-0000000000c3';
  j jsonb; t text; n int; n2 int; x record; q0 int;
begin
  select id into u_view from auth.users where email='qa-f1-viewonly@qa.olras.invalid';

  ---------------- A. settings and local date ----------------
  insert into f3(step,result) values ('A1 defaults (no setting stored)',
    format('due_soon_days=%s zone=%s local_today=%s jamaica_date=%s utc_date=%s',
      public.returns_due_soon_days(), public.returns_local_time_zone(), today,
      (now() at time zone 'America/Jamaica')::date, (now() at time zone 'UTC')::date));
  insert into site_settings(key,value) values ('returns.local_time_zone','"Pacific/Pago_Pago"');
  insert into f3(step,result) values ('A2 zone setting changed to Pacific/Pago_Pago',
    format('local_today=%s expected=%s', public.returns_local_today(), (now() at time zone 'Pacific/Pago_Pago')::date));
  update site_settings set value='"Not/AZone"' where key='returns.local_time_zone';
  insert into f3(step,result) values ('A3 invalid zone falls back', public.returns_local_time_zone());
  delete from site_settings where key='returns.local_time_zone';

  ---------------- B. derivation ----------------
  insert into sectors(id,name) values (s1,'QA-F3 Sector One'),(s2,'QA-F3 Sector Two');
  insert into return_definitions(id,code,name,frequency,status,requires_declaration,due_days_after_period_end) values
    (d1,'QA-F3-Q','QA-F3 Quarterly Return','QUARTERLY','ACTIVE',false,30),
    (d2,'QA-F3-M','QA-F3 Monthly Return','MONTHLY','ACTIVE',false,15),
    (d3,'QA-F3-A','QA-F3 Annual Return','ANNUAL','ACTIVE',false,120);
  insert into reporting_obligation_rules(id,return_definition_id,code,name,sector_id,requires_active_license,priority,effective_from,is_active) values
    (r1,d1,'QA-F3-R1','QA-F3 rule sector one',s1,true,10,'2024-01-01',true),
    (r2,d2,'QA-F3-R2','QA-F3 rule sector two',s2,true,10,'2024-01-01',true),
    (r3,d3,'QA-F3-R3','QA-F3 rule any licence',null,true,10,'2024-01-01',true);
  insert into licensees(id,name) values (ec,'QA-F3 Institution C'),(ed,'QA-F3 Institution D'),(ee,'QA-F3 Institution E');

  -- B1: no licence -> manual re-derive reports a reason
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  j := public.returns_derive_entity_obligations(ec);
  insert into f3(step,result) values ('B1 re-derive, institution without licence', j::text);
  perform set_config('request.jwt.claims', '', true);

  -- B2: licence in sector one becomes active on insert (valid from 10 days ago)
  begin
    insert into licenses(id,holder_id,license_type,sector_id,status,valid_from) values (l1,ec,'QA-F3',s1,'active',now()-interval '10 days');
    t := 'inserted as active';
  exception when others then
    t := 'active refused by the existing licence decision gate ('||sqlstate||'); inserted as approved instead';
    insert into licenses(id,holder_id,license_type,sector_id,status,valid_from) values (l1,ec,'QA-F3',s1,'approved',now()-interval '10 days');
  end;
  insert into f3(step,result) values ('B2 licence L1 (sector one) created', t);
  for x in select d.code, o.effective_from, o.status, o.created_by,
                  (select count(*) from reporting_periods p where p.entity_reporting_obligation_id=o.id) periods,
                  (select count(*) from reporting_periods p where p.entity_reporting_obligation_id=o.id and p.due_date < today) overdue
             from entity_reporting_obligations o join return_definitions d on d.id=o.return_definition_id
            where o.entity_id=ec order by d.code loop
    insert into f3(step,result) values ('B2 obligation after L1', format('%s start=%s (L1 valid-from=%s) periods=%s already-overdue=%s', x.code, x.effective_from, today-10, x.periods, x.overdue));
  end loop;
  select count(*) into n from entity_reporting_obligations where entity_id=ec and return_definition_id=d2;
  insert into f3(step,result) values ('B2 sector-two rule not derived from a sector-one licence', case when n=0 then 'correct: 0' else 'WRONG: '||n end);

  -- B3: second licence, sector two, valid from 400 days ago, becomes active by status change
  insert into licenses(id,holder_id,license_type,sector_id,status,valid_from) values (l2,ec,'QA-F3',s2,'pending',now()-interval '400 days');
  select count(*) into n from entity_reporting_obligations where entity_id=ec;
  update licenses set status='approved' where id=l2;
  select count(*) into n2 from entity_reporting_obligations where entity_id=ec;
  insert into f3(step,result) values ('B3 L2 pending -> approved', format('obligations before=%s after=%s', n, n2));
  for x in select d.code, o.effective_from from entity_reporting_obligations o join return_definitions d on d.id=o.return_definition_id where o.entity_id=ec order by d.code loop
    insert into f3(step,result) values ('B3 start dates', format('%s start=%s  (L1=%s, L2=%s)', x.code, x.effective_from, today-10, today-400));
  end loop;

  -- B4: manual re-derive, exact counts
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  j := public.returns_derive_entity_obligations(ec);
  insert into f3(step,result) values ('B4 re-derive, nothing to do', j::text);
  update reporting_obligation_rules set is_active=false where id=r3;
  j := public.returns_derive_entity_obligations(ec);
  insert into f3(step,result) values ('B4 re-derive after rule R3 switched off', j::text);
  j := public.returns_derive_entity_obligations(ec);
  insert into f3(step,result) values ('B4 re-derive again', j::text);
  -- B5: permission unchanged
  perform set_config('request.jwt.claims', json_build_object('sub',u_view,'role','authenticated')::text, true);
  begin j := public.returns_derive_entity_obligations(ec); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f3(step,result) values ('B5 re-derive by a view-only staff user', t);
  perform set_config('request.jwt.claims', '', true);

  -- B6: an active licence attached to an institution through the licence link
  insert into licenses(id,holder_id,license_type,sector_id,status,valid_from) values (l3,gen_random_uuid(),'QA-F3',s1,'approved',now()-interval '3 days');
  select count(*) into n from entity_reporting_obligations where entity_id=ed;
  insert into entity_licenses(entity_id,license_id,effective_from,is_primary,source) values (ed,l3,now(),true,'MANUAL');
  select count(*) into n2 from entity_reporting_obligations where entity_id=ed;
  insert into f3(step,result) values ('B6 licence attached to institution D', format('obligations before=%s after=%s, start=%s (valid-from=%s)', n, n2,
    (select min(effective_from) from entity_reporting_obligations where entity_id=ed), today-3));

  ---------------- C. staged overdue sweep ----------------
  insert into entity_reporting_obligations(id,entity_id,return_definition_id,origin,frequency,effective_from) values (ob,ee,d1,'AD_HOC','QUARTERLY','2025-01-01');
  -- periods created 60 days ago, except the back-filled one (created now)
  insert into reporting_periods(id,entity_reporting_obligation_id,period_label,period_start,period_end,due_date,status,created_at) values
    (p45,ob,'QA 45 late', '2025-01-01','2025-03-31', today-45,'OPEN', now()-interval '200 days'),
    (psub,ob,'QA submitted','2025-04-01','2025-06-30', today-20,'OPEN', now()-interval '200 days');
  insert into reporting_periods(id,entity_reporting_obligation_id,period_label,period_start,period_end,due_date,status) values
    (pbf,ob,'QA back-filled','2025-07-01','2025-09-30', today-40,'OPEN');
  insert into return_filings(id,filing_reference,entity_id,entity_reporting_obligation_id,reporting_period_id,return_definition_id,status,current_version_number)
    values (gen_random_uuid(),'QA-F3-SUB',ee,ob,psub,d1,'SUBMITTED',1);
  select count(*) into q0 from notification_event_queue where event_key='return.overdue';

  j := public.returns_overdue_sweep(null);
  insert into f3(step,result) values ('C1 first staged run', j::text);
  insert into f3(step,result) values ('C1 first-run summary stored',
    (select format('started_on=%s late_30_plus_count=%s contains QA 45 late=%s contains back-filled=%s',
        value->>'started_on', value->>'late_30_plus_count',
        exists(select 1 from jsonb_array_elements(value->'late_30_plus_at_start') e where e->>'reporting_period_id'=p45::text),
        exists(select 1 from jsonb_array_elements(value->'late_30_plus_at_start') e where e->>'reporting_period_id'=pbf::text))
       from returns_job_state where key='overdue_staging'));
  insert into f3(step,result) values ('C1 QA 45 late stages',
    (select string_agg(stage||case when is_baseline then ':baseline' else ':acted' end, ', ' order by days_late, stage) from return_overdue_events where reporting_period_id=p45));
  insert into f3(step,result) values ('C1 submitted return has no stage', (select count(*)::text from return_overdue_events where reporting_period_id=psub));
  insert into f3(step,result) values ('C1 notices / escalations created on first run for these periods',
    format('notices=%s escalations=%s',
      (select count(*) from notification_event_queue where event_key='return.overdue' and entity_id in (p45,pbf,psub)),
      (select count(*) from prudential_escalations where related_id in (p45,pbf,psub))));

  -- periods that reach a stage today (created 60 days ago, so not baseline)
  insert into reporting_periods(id,entity_reporting_obligation_id,period_label,period_start,period_end,due_date,status,created_at) values
    (p1, ob,'QA day 1', '2025-10-01','2025-12-31', today-1, 'OPEN', now()-interval '60 days'),
    (p7, ob,'QA day 7', '2026-01-01','2026-03-31', today-7, 'OPEN', now()-interval '60 days'),
    (p30,ob,'QA day 30','2026-04-01','2026-06-30', today-30,'OPEN', now()-interval '60 days'),
    (pex,ob,'QA extension','2026-07-01','2026-09-30', today-10,'OPEN', now()-interval '60 days');
  insert into return_filings(id,filing_reference,entity_id,entity_reporting_obligation_id,reporting_period_id,return_definition_id,status,current_version_number)
    values (f30,'QA-F3-D30',ee,ob,p30,d1,'DRAFT',1);
  insert into return_filing_extensions(entity_id,reporting_period_id,entity_reporting_obligation_id,original_due_date,requested_due_date,reason,status,requested_by)
    values (ee,pex,ob,today-10,today+20,'QA-F3 extension request','REQUESTED',u_admin);

  j := public.returns_overdue_sweep(null);
  insert into f3(step,result) values ('C2 second run (stages reached today)', j::text);
  for x in select p.period_label, string_agg(e.stage||case when e.is_baseline then ':baseline' else ':acted' end, ', ' order by case e.stage when 'LATE' then 1 when 'FOLLOW_UP' then 2 else 3 end) st
             from reporting_periods p left join return_overdue_events e on e.reporting_period_id=p.id
            where p.id in (p1,p7,p30,pex) group by p.period_label order by p.period_label loop
    insert into f3(step,result) values ('C2 stages', format('%s -> %s', x.period_label, coalesce(x.st,'none (paused)')));
  end loop;
  insert into f3(step,result) values ('C2 notices queued',
    (select format('day1=%s day7=%s day30=%s (filing-based) extension=%s',
       (select count(*) from notification_event_queue where event_key='return.overdue' and entity_id=p1),
       (select count(*) from notification_event_queue where event_key='return.overdue' and entity_id=p7),
       (select count(*) from notification_event_queue where event_key='return.overdue' and entity_id=f30),
       (select count(*) from notification_event_queue where event_key='return.overdue' and entity_id=pex))));
  for x in select pe.related_type, pe.related_id, pe.escalation_type, pe.status, pe.priority, pe.created_by, pe.escalation_id,
                  pe.evidence->>'return_filing_id' fid, pe.reason,
                  (select e.prudential_escalation_id = pe.id from return_overdue_events e where e.reporting_period_id=p30 and e.stage='ESCALATED') linked
             from prudential_escalations pe where pe.entity_id=ee loop
    insert into f3(step,result) values ('C2 prudential escalation', format('related_type=%s period_match=%s type=%s status=%s priority=%s creator=%s hub_entry=%s filing_in_evidence=%s linked_from_event=%s reason=%s',
      x.related_type, x.related_id=p30, x.escalation_type, x.status, x.priority, coalesce(x.created_by::text,'system'), x.escalation_id is not null, x.fid=f30::text, x.linked, x.reason));
  end loop;
  insert into f3(step,result) values ('C2 escalation hub entry',
    (select format('%s status=%s module=%s', escalation_ref, status, source_module) from escalations where id=(select escalation_id from prudential_escalations where related_id=p30)));

  -- re-run the same day: nothing new
  select count(*) into n from return_overdue_events where entity_id=ee;
  select count(*) into n2 from notification_event_queue where event_key='return.overdue';
  j := public.returns_overdue_sweep(null);
  insert into f3(step,result) values ('C3 re-run same day', format('%s | events before=%s after=%s | notices before=%s after=%s | escalations=%s', j::text, n,
    (select count(*) from return_overdue_events where entity_id=ee), n2,
    (select count(*) from notification_event_queue where event_key='return.overdue'),
    (select count(*) from prudential_escalations where entity_id=ee)));

  -- filing the return afterwards leaves the escalation open; resolving it never reopens one
  update return_filings set status='SUBMITTED' where id=f30;
  j := public.returns_overdue_sweep(null);
  insert into f3(step,result) values ('C4 return filed afterwards', 'escalation status='||(select status from prudential_escalations where related_id=p30));
  update return_filings set status='DRAFT' where id=f30;
  update prudential_escalations set status='resolved' where related_id=p30;
  j := public.returns_overdue_sweep(null);
  insert into f3(step,result) values ('C4 after the escalation is resolved', format('escalations for the period=%s sweep=%s', (select count(*) from prudential_escalations where related_id=p30), j::text));

  -- a signed-in caller cannot look ahead
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  j := public.returns_overdue_sweep(today+60);
  insert into f3(step,result) values ('C5 run asked for a future date', j::text);
  perform set_config('request.jwt.claims', json_build_object('sub',u_view,'role','authenticated')::text, true);
  begin j := public.returns_overdue_sweep(null); t := 'NOT REFUSED'; exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f3(step,result) values ('C5 sweep by a view-only staff user', t);
  perform set_config('request.jwt.claims', '', true);

  ---------------- D. extensions ----------------
  -- test-only: move the staging start back so a stage reached during a pause is not a baseline stage
  update returns_job_state set value = value || jsonb_build_object('started_on', (today-365)::text) where key='overdue_staging';
  update return_filing_extensions set status='REFUSED', decision_reason='QA-F3 refused', decided_by=u_admin, decided_at=now() where reporting_period_id=pex;
  j := public.returns_overdue_sweep(null);
  insert into f3(step,result) values ('D1 extension refused: counted from the original due date',
    format('%s | stages=%s | notices=%s', j::text,
      (select string_agg(stage||case when is_baseline then ':baseline' else ':acted' end, ', ' order by days_late, stage) from return_overdue_events where reporting_period_id=pex),
      (select count(*) from notification_event_queue where event_key='return.overdue' and entity_id=pex)));
  -- granted: what returns_decide_extension does (status GRANTED + the period's due date moved)
  insert into return_filing_extensions(entity_id,reporting_period_id,entity_reporting_obligation_id,original_due_date,requested_due_date,granted_due_date,reason,status,requested_by,decided_by,decided_at)
    values (ee,p1,ob,today-1,today+3,today+3,'QA-F3 granted','GRANTED',u_admin,u_admin,now());
  update reporting_periods set due_date=today+3 where id=p1;
  update reporting_periods set due_date=today-6 where id=p7;   -- as if granted: 1 day late on the new date, LATE already recorded
  select count(*) into n from return_overdue_events where reporting_period_id in (p1,p7);
  j := public.returns_overdue_sweep(null);
  insert into f3(step,result) values ('D2 extension granted: counted from the new due date',
    format('events before=%s after=%s (no stage repeated, none while the new date is not passed)', n, (select count(*) from return_overdue_events where reporting_period_id in (p1,p7))));

  ---------------- E. daily job ----------------
  insert into reporting_periods(id,entity_reporting_obligation_id,period_label,period_start,period_end,due_date,status,created_at) values
    (psch, ob,'QA scheduled ended','2026-10-01', today-1, today+29,'SCHEDULED', now()-interval '60 days'),
    (psoon,ob,'QA due in 5','2027-01-01','2027-01-31', today+5,'OPEN', now()-interval '60 days'),
    (psoon2,ob,'QA due in 10','2027-02-01','2027-02-28', today+10,'OPEN', now()-interval '60 days');
  select count(*) into n from reporting_periods;
  j := public.returns_daily_run();
  insert into f3(step,result) values ('E1 daily run', j::text);
  insert into f3(step,result) values ('E1 ended scheduled period', (select status||' opened_at set='||(opened_at is not null) from reporting_periods where id=psch));
  insert into f3(step,result) values ('E1 due-soon reminders',
    format('due in 5: reminded=%s queued=%s | due in 10: reminded=%s queued=%s | event used=%s',
      (select due_soon_notified_at is not null from reporting_periods where id=psoon),
      (select count(*) from notification_event_queue where entity_id=psoon and event_key='compliance.return_due'),
      (select due_soon_notified_at is not null from reporting_periods where id=psoon2),
      (select count(*) from notification_event_queue where entity_id=psoon2 and event_key='compliance.return_due'),
      (select string_agg(distinct event_key, ',') from notification_event_queue where entity_id in (psoon,psoon2))));
  insert into f3(step,result) values ('E1 reminder payload', (select payload::text from notification_event_queue where entity_id=psoon limit 1));
  select count(*) into n2 from reporting_periods;
  j := public.returns_daily_run();
  insert into f3(step,result) values ('E2 daily run again same day', format('%s | periods before=%s after=%s | reminders for due in 5=%s', j::text, n2,
    (select count(*) from reporting_periods), (select count(*) from notification_event_queue where entity_id=psoon)));
  insert into site_settings(key,value) values ('returns.due_soon_days','14');
  j := public.returns_daily_run();
  insert into f3(step,result) values ('E3 setting changed to 14 days', format('days=%s | due in 10: reminded=%s queued=%s', public.returns_due_soon_days(),
    (select due_soon_notified_at is not null from reporting_periods where id=psoon2),
    (select count(*) from notification_event_queue where entity_id=psoon2)));
  -- forward-only generation: the fixture obligation from Fix 1 (periods up to 2026 Q3) gains no history
  for x in select o.id, d.code, min(p.period_start) first_start, max(p.period_start) last_start, count(*) c
             from entity_reporting_obligations o join return_definitions d on d.id=o.return_definition_id
             join reporting_periods p on p.entity_reporting_obligation_id=o.id
            where o.id in ('f1000000-0000-4000-8000-0000000000a1', ob) group by o.id, d.code loop
    insert into f3(step,result) values ('E4 periods after the job', format('%s first=%s last=%s count=%s', x.code, x.first_start, x.last_start, x.c));
  end loop;
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  begin j := public.returns_daily_run(); t := 'NOT REFUSED'; exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f3(step,result) values ('E5 daily job called by a signed-in Super Administrator', t);
  perform set_config('request.jwt.claims', '', true);
end $$;
select n, step, result from f3 order by n;
rollback;
