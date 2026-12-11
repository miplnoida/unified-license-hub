-- Fix 8 of 12 - Prudential assessments and risk of record: verification.
--
-- ============================================================================================
-- SECTION 0 - RUN BEFORE ACCEPTING. READ-ONLY. Changes nothing.
-- Each statement can be run on its own against the app.
-- ============================================================================================
-- 0a. THE STARTING RISK OF RECORD. One row per institution: the approved or closed assessment the
--     migration will take (latest period end, then latest approval). Institutions with no approved
--     assessment get no entry and show "No risk of record".
select l.name as institution, a.id as assessment_id, a.overall_rating, a.period_start, a.period_end,
       a.approved_at, a.status
  from (select distinct on (pa.entity_id) pa.*
          from public.prudential_assessments pa
         where pa.status in ('approved', 'closed')
         order by pa.entity_id, pa.period_end desc nulls last, pa.approved_at desc nulls last, pa.created_at desc) a
  join public.licensees l on l.id = a.entity_id
 order by l.name;

-- 0b. WHAT THE INSTITUTION PAGE STOPS SHOWING. Institutions whose newest assessment (the rating
--     shown today) is not approved: after Fix 8 the page shows the approved rating instead, or none.
select l.name as institution, n.status as newest_status, n.overall_rating as shown_today,
       (select a.overall_rating from public.prudential_assessments a
         where a.entity_id = n.entity_id and a.status in ('approved', 'closed')
         order by a.period_end desc nulls last, a.approved_at desc nulls last, a.created_at desc limit 1) as shown_after
  from (select distinct on (pa.entity_id) pa.* from public.prudential_assessments pa
         order by pa.entity_id, pa.created_at desc) n
  join public.licensees l on l.id = n.entity_id
 where n.status not in ('approved', 'closed')
 order by l.name;

-- 0c. Assessments in progress that cannot be approved as they stand after Fix 8, and why.
select a.id, l.name as institution, a.status,
       case when a.return_filing_id is null then 'no filing linked: link one or record why none was relied on'
            when f.entity_id is distinct from a.entity_id then 'linked filing belongs to another institution'
            when f.accepted_version_id is null then 'linked filing has no accepted version'
            when f.accepted_version_id is distinct from a.return_filing_version_id then 'linked version is not the accepted version'
       end as blocked_because
  from public.prudential_assessments a
  join public.licensees l on l.id = a.entity_id
  left join public.return_filings f on f.id = a.return_filing_id
 where a.status in ('draft', 'returned_for_revision', 'submitted', 'reviewed')
   and (a.return_filing_id is null or f.entity_id is distinct from a.entity_id
        or f.accepted_version_id is null or f.accepted_version_id is distinct from a.return_filing_version_id)
 order by l.name;

-- 0d. Assessments waiting for review or approval where the person who would act prepared them.
--     After Fix 8 the creator (and anyone recorded as saving it) cannot review or approve, and the
--     reviewer cannot approve.
select a.id, l.name as institution, a.status,
       (select p.full_name from public.profiles p where p.id = a.created_by) as created_by,
       (select p.full_name from public.profiles p where p.id = a.reviewed_by) as reviewed_by,
       a.reviewed_by = a.created_by as reviewed_by_its_creator
  from public.prudential_assessments a join public.licensees l on l.id = a.entity_id
 where a.status in ('submitted', 'reviewed')
 order by l.name;

-- 0e. Suggestions and snapshots stored from the browser before Fix 8 (kept as they are; not changed).
select count(*) filter (where auto_suggested_rating is not null) as assessments_with_stored_suggestion,
       count(*) filter (where coalesce(signal_snapshot, '{}'::jsonb) <> '{}'::jsonb
                          and signal_snapshot->>'built_by' is distinct from 'server') as snapshots_from_browser
  from public.prudential_assessments;

-- 0f. Staff who can read prudential records today and whether they will read the risk of record.
--     The risk of record is staff only: an institution link never qualifies.
select p.full_name, p.email, public.is_internal_staff(p.id) as internal_staff,
       public.has_permission(p.id, 'prudential_supervision', 'view_all_entities') as view_all,
       exists (select 1 from public.entity_user_access e where e.user_id = p.id) as has_institution_link
  from public.profiles p
 where public.has_permission(p.id, 'prudential_supervision', 'view')
   and not public.is_super_admin(p.id)
 order by internal_staff, p.full_name;

-- 0g. AFTER ACCEPTING: the entries created (expect source = backfill, one current per institution).
-- select l.name, r.version_number, r.overall_rating, r.period_end, r.approved_at, r.is_current, r.source
--   from public.prudential_risk_of_record r join public.licensees l on l.id = r.entity_id order by 1, 2;

-- ============================================================================================
-- SECTION 1 - behaviour checks. ISOLATED DRAFT DATABASE ONLY. One transaction, ROLLED BACK.
-- Uses the committed synthetic Fix 1 fixtures (QA-F1 Institutions A and B, QA-F1 personas).
-- Extra permissions, links and records are created inside the transaction and rolled back.
-- ============================================================================================
\set ON_ERROR_STOP on
begin;
create temp table f8(n serial, step text, result text) on commit drop;
do $$
declare
  u_admin uuid := '00000000-0000-4000-8000-000000000001';
  u_auth uuid; u_rev uuid; u_app uuid; u_ent uuid;
  ea uuid := 'f1000000-0000-4000-8000-00000000000a';
  eb uuid := 'f1000000-0000-4000-8000-00000000000b';
  fa uuid := 'f1000000-0000-4000-8000-0000000000a4';  -- A, accepted
  fa_v uuid := 'f1000000-0000-4000-8000-0000000000a6';
  fa_draft uuid := 'f1000000-0000-4000-8000-0000000000a5';  -- A, not accepted
  fb uuid := 'f1000000-0000-4000-8000-0000000000b4';  -- B
  fb_v uuid := 'f1000000-0000-4000-8000-0000000000b6';
  m_pru uuid; all_scope uuid;
  a public.prudential_assessments; a1 uuid; a2 uuid; a3 uuid; a4 uuid; a5 uuid; a6 uuid;
  r1 uuid; t text; j jsonb; n int;
begin
  select id into u_auth from auth.users where email='qa-f1-prudential@qa.olras.invalid';  -- author
  select id into u_rev  from auth.users where email='qa-f1-officer@qa.olras.invalid';     -- reviewer
  select id into u_app  from auth.users where email='qa-f1-viewonly@qa.olras.invalid';    -- approver / contributor
  select id into u_ent  from auth.users where email='qa-f1-entity-a@qa.olras.invalid';    -- institution user
  select id into m_pru from sec_modules where key='prudential_supervision';
  select id into all_scope from sec_scope_types where key='all';

  ---------------- personas (rolled back) ----------------
  insert into sec_role_permissions(role_id, permission_id)
  select r.id, p.id from sec_roles r, sec_permissions p
   where r.name in ('Returns Officer','Read Only') and p.module_id=m_pru
     and p.key in ('view','workflow_action','record_camels_assessment')
  on conflict do nothing;
  insert into sec_role_scopes(role_id, module_id, scope_type_id)
  select r.id, m_pru, all_scope from sec_roles r where r.name in ('Returns Officer','Read Only');
  -- institution user: prudential view through its role AND a current link to Institution A
  insert into sec_role_permissions(role_id, permission_id)
  select r.id, p.id from sec_roles r, sec_permissions p
   where r.name='Licensee Primary User' and p.module_id=m_pru and p.key='view'
  on conflict do nothing;
  insert into entity_user_access(user_id, entity_id, access_type)
  values (u_ent, ea, (select enumlabel from pg_enum where enumtypid=(select atttypid from pg_attribute
            where attrelid='public.entity_user_access'::regclass and attname='access_type') order by enumsortorder limit 1)::text::public.entity_access_type);
  insert into f8(step,result) values ('P0 personas',
    format('author camels=%s wf=%s | reviewer wf=%s | approver wf=%s | institution user view=%s can_read_prudential_entity=%s',
      has_permission(u_auth,'prudential_supervision','record_camels_assessment'),
      has_permission(u_auth,'prudential_supervision','workflow_action'),
      has_permission(u_rev,'prudential_supervision','workflow_action'),
      has_permission(u_app,'prudential_supervision','workflow_action'),
      has_permission(u_ent,'prudential_supervision','view'),
      can_read_prudential_entity(u_ent, ea)));

  ---------------- A. PRU-06 nothing from the browser ----------------
  perform set_config('request.jwt.claims', json_build_object('sub',u_auth,'role','authenticated')::text, true);
  a := prudential_assessment_create(ea,'2026-04-01','2026-06-30', fa, fb_v, '{}'::jsonb,
         'QA-F8 assessment one rationale', '{"built_by":"browser","breaches":[{"metric_key":"FAKE"}]}'::jsonb, '1');
  a1 := a.id;
  insert into f8(step,result) values ('A1 create with a browser suggestion, snapshot and another institution''s version',
    format('suggestion=%s | snapshot built_by=%s fake breach kept=%s | version is A''s accepted version=%s',
      coalesce(a.auto_suggested_rating,'(none)'), a.signal_snapshot->>'built_by',
      (a.signal_snapshot->'breaches')::text like '%FAKE%', a.return_filing_version_id = fa_v));
  a := prudential_assessment_save_draft(a1, '{"overall_rating":"3","auto_suggested_rating":"1","signal_snapshot":{"built_by":"browser"},"return_filing_version_id":"f1000000-0000-4000-8000-0000000000b6"}'::jsonb);
  insert into f8(step,result) values ('A2 save draft with a browser suggestion, snapshot and version',
    format('rating=%s | suggestion=%s | snapshot built_by=%s | version unchanged=%s',
      a.overall_rating, coalesce(a.auto_suggested_rating,'(none)'), a.signal_snapshot->>'built_by', a.return_filing_version_id = fa_v));
  perform prudential_component_rating_save(a1,'CAPITAL','3','QA-F8 capital narrative text', null, '[]'::jsonb, '1', '{"from":"browser"}'::jsonb);
  insert into f8(step,result) values ('A3 component rating with a browser suggestion',
    (select format('rating=%s | suggestion=%s | source=%s', rating, coalesce(auto_suggested_rating,'(none)'), suggestion_source::text)
       from prudential_assessment_component_ratings where assessment_id=a1 and component_code='CAPITAL'));
  insert into f8(step,result) values ('A4 snapshot contents built from the bound filing',
    (select format('filing=%s version=%s metrics=%s breaches=%s stress=%s', signal_snapshot->>'filing_reference',
        signal_snapshot->>'version_number', jsonb_array_length(signal_snapshot->'metrics'),
        jsonb_array_length(signal_snapshot->'breaches'), jsonb_array_length(signal_snapshot->'stress_events'))
       from prudential_assessments where id=a1));

  ---------------- B. PRU-07 own filing, accepted version ----------------
  begin perform prudential_assessment_create(ea,'2026-04-01','2026-06-30', fb); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f8(step,result) values ('B1 create linked to another institution''s filing', t);
  begin perform prudential_assessment_save_draft(a1, jsonb_build_object('return_filing_id', fb)); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f8(step,result) values ('B2 save draft re-linking to another institution''s filing', t);
  begin perform prudential_assessment_save_draft(a1, '{"no_filing_relied_on":true,"no_filing_reason":"QA-F8 on-site examination"}'::jsonb); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f8(step,result) values ('B3 "no filing relied on" while a filing is linked', t);

  ---------------- C. PRU-08 separation and freeze ----------------
  a := prudential_assessment_transition(a1,'submitted');
  insert into f8(step,result) values ('C1 author submits', format('status=%s snapshot built_by=%s frozen_at set=%s',
    a.status, a.signal_snapshot->>'built_by', a.submitted_at is not null));
  begin perform prudential_component_rating_save(a1,'CAPITAL','1','QA-F8 change after submission'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f8(step,result) values ('C2 component rating changed after submission (routine)', t);
  begin update prudential_assessment_component_ratings set rating='1' where assessment_id=a1; t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f8(step,result) values ('C3 component rating changed after submission (table write)', t);
  begin perform prudential_assessment_save_draft(a1, '{"overall_rating":"1"}'::jsonb); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f8(step,result) values ('C4 draft content changed after submission', t);
  begin perform prudential_assessment_transition(a1,'reviewed'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f8(step,result) values ('C5 author reviews own assessment', t);
  begin perform prudential_assessment_transition(a1,'returned_for_revision','QA-F8 author returns own work'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f8(step,result) values ('C6 author returns own assessment', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_app,'role','authenticated')::text, true);
  begin perform prudential_assessment_transition(a1,'approved','QA-F8 approval without review'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f8(step,result) values ('C7 approval straight from submitted', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_rev,'role','authenticated')::text, true);
  a := prudential_assessment_transition(a1,'reviewed');
  insert into f8(step,result) values ('C8 another officer reviews', format('status=%s reviewed_by is reviewer=%s', a.status, a.reviewed_by=u_rev));
  begin perform prudential_assessment_transition(a1,'approved','QA-F8 reviewer approves'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f8(step,result) values ('C9 reviewer approves', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_auth,'role','authenticated')::text, true);
  begin perform prudential_assessment_transition(a1,'approved','QA-F8 author approves'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f8(step,result) values ('C10 author approves', t);
  insert into f8(step,result) values ('C11 what the screen is told about each person',
    format('author %s', prudential_assessment_actor_role(a1)::text));
  perform set_config('request.jwt.claims', json_build_object('sub',u_rev,'role','authenticated')::text, true);
  update f8 set result = result || format(' | reviewer %s', prudential_assessment_actor_role(a1)::text) where step like 'C11%';

  ---------------- D. PRU-05 risk of record ----------------
  -- something changes between submission and approval: a new breach on the bound filing
  -- a new detection run on the bound version after submission: it finds one new breach and no
  -- longer carries the one that was current at submission
  insert into prudential_detection_runs(id, entity_id, return_filing_id, return_filing_version_id, status, trigger_kind, started_at, completed_at)
  values ('f8000000-0000-4000-8000-0000000000d1', ea, fa, fa_v, 'COMPLETED', 'manual_sweep', now() + interval '1 second', now() + interval '1 second');
  insert into return_threshold_breaches(metric_key, level, value, threshold_value, comparator, risk_level, entity_id, return_filing_id, return_filing_version_id, detection_source, detection_run_id)
  values ('QA_F8_METRIC','breach',5,8,'>=','red', ea, fa, fa_v, 'CANONICAL_ENGINE', 'f8000000-0000-4000-8000-0000000000d1');
  perform set_config('request.jwt.claims', json_build_object('sub',u_app,'role','authenticated')::text, true);
  a := prudential_assessment_transition(a1,'approved','QA-F8 approved by a third officer');
  select id into r1 from prudential_risk_of_record where assessment_id=a1;
  insert into f8(step,result) values ('D1 third officer approves: risk of record published',
    (select format('status=%s | version=%s current=%s rating=%s source=%s reviewed_by reviewer=%s approved_by approver=%s components=%s',
        a.status, version_number, is_current, overall_rating, source, reviewed_by=u_rev, approved_by=u_app, component_ratings::text)
       from prudential_risk_of_record where id=r1));
  insert into f8(step,result) values ('D2 evidence stored with the entry',
    (select format('filing=%s v%s | snapshot built_by=%s frozen_at=%s | note=%s | submitted snapshot kept (no QA_F8_METRIC breach in it)=%s',
        evidence->'filing'->>'filing_reference', evidence->'filing'->>'version_number',
        evidence->'signal_snapshot'->>'built_by', (evidence->>'signal_snapshot_frozen_at') is not null,
        evidence->>'changed_since_submission', (evidence->'signal_snapshot'->'breaches')::text not like '%QA_F8_METRIC%')
       from prudential_risk_of_record where id=r1));
  begin update prudential_risk_of_record set overall_rating='1' where id=r1; t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f8(step,result) values ('D3 entry changed afterwards (trusted backend)', t);
  insert into f8(step,result) values ('D4 publication audit record',
    (select count(*)::text||' row(s)' from audit_logs where entity_id=a1::text and action='prudential_risk_of_record_published'));

  -- a draft with a different rating must not show on the institution page
  perform set_config('request.jwt.claims', json_build_object('sub',u_auth,'role','authenticated')::text, true);
  a := prudential_assessment_create(ea,'2026-07-01','2026-09-30');
  a2 := a.id;
  perform prudential_assessment_save_draft(a2, '{"overall_rating":"5","rationale":"QA-F8 later draft, not approved"}'::jsonb);
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  j := prudential_entity_state(ea);
  insert into f8(step,result) values ('D5 institution state while a newer draft says 5',
    format('state keys with a rating: %s', (select string_agg(k||'='||coalesce(v,'null'), ', ' order by k)
       from jsonb_each_text(j) e(k,v) where k ilike '%rating%' or k ilike '%risk_of_record%')));
  insert into f8(step,result) values ('D6 current risk of record (reader the screens use)', prudential_risk_of_record_current(ea)::text);

  -- no filing: refused, then the author's mark
  perform set_config('request.jwt.claims', json_build_object('sub',u_auth,'role','authenticated')::text, true);
  begin perform prudential_assessment_save_draft(a2, '{"no_filing_relied_on":true,"no_filing_reason":"short"}'::jsonb); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f8(step,result) values ('D7 "no filing relied on" with a reason under 10 characters', t);
  perform prudential_assessment_transition(a2,'submitted');
  perform set_config('request.jwt.claims', json_build_object('sub',u_rev,'role','authenticated')::text, true);
  perform prudential_assessment_transition(a2,'reviewed');
  perform set_config('request.jwt.claims', json_build_object('sub',u_app,'role','authenticated')::text, true);
  begin perform prudential_assessment_transition(a2,'approved','QA-F8 approval with no filing'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f8(step,result) values ('D8 approval with no filing and no recorded reason', t);
  a := prudential_assessment_transition(a2,'returned_for_revision','QA-F8 returned at the decision stage');
  insert into f8(step,result) values ('D9 approver returns it at the decision stage', 'status='||a.status);
  perform set_config('request.jwt.claims', json_build_object('sub',u_auth,'role','authenticated')::text, true);
  a := prudential_assessment_save_draft(a2, '{"no_filing_relied_on":true,"no_filing_reason":"QA-F8 based on the on-site examination of September"}'::jsonb);
  insert into f8(step,result) values ('D10 author records "no filing relied on" after the return', format('mark=%s reason=%s', a.no_filing_relied_on, a.no_filing_reason));
  perform prudential_assessment_transition(a2,'submitted');
  begin perform prudential_assessment_save_draft(a2, '{"no_filing_reason":"QA-F8 changed after submission"}'::jsonb); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f8(step,result) values ('D11 reason changed after submission (routine)', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_rev,'role','authenticated')::text, true);
  perform prudential_assessment_transition(a2,'reviewed');
  perform set_config('request.jwt.claims', json_build_object('sub',u_app,'role','authenticated')::text, true);
  a := prudential_assessment_transition(a2,'approved','QA-F8 approved with no filing relied on');
  insert into f8(step,result) values ('D12 later period approved: becomes current, earlier one kept',
    (select string_agg(format('v%s %s..%s rating=%s current=%s superseded=%s', version_number, period_start, period_end, overall_rating, is_current, superseded_at is not null), ' | ' order by version_number)
       from prudential_risk_of_record where entity_id=ea));
  insert into f8(step,result) values ('D13 evidence of the no-filing entry',
    (select evidence->>'no_filing_relied_on' from prudential_risk_of_record where assessment_id=a2));

  -- an OLDER period approved later: numbered history entry, current stays
  perform set_config('request.jwt.claims', json_build_object('sub',u_auth,'role','authenticated')::text, true);
  a := prudential_assessment_create(ea,'2026-01-01','2026-03-31'); a3 := a.id;
  perform prudential_assessment_save_draft(a3, '{"overall_rating":"4","no_filing_relied_on":true,"no_filing_reason":"QA-F8 older period, examination based"}'::jsonb);
  perform prudential_assessment_transition(a3,'submitted');
  perform set_config('request.jwt.claims', json_build_object('sub',u_rev,'role','authenticated')::text, true);
  perform prudential_assessment_transition(a3,'reviewed');
  perform set_config('request.jwt.claims', json_build_object('sub',u_app,'role','authenticated')::text, true);
  perform prudential_assessment_transition(a3,'approved','QA-F8 older period approved later');
  insert into f8(step,result) values ('D14 older period approved later: history only',
    (select string_agg(format('v%s end=%s rating=%s current=%s', version_number, period_end, overall_rating, is_current), ' | ' order by version_number)
       from prudential_risk_of_record where entity_id=ea));

  -- the SAME period as the current entry approved again: re-assessment, later approval wins
  perform set_config('request.jwt.claims', json_build_object('sub',u_auth,'role','authenticated')::text, true);
  a := prudential_assessment_create(ea,'2026-07-01','2026-09-30'); a4 := a.id;
  perform prudential_assessment_save_draft(a4, '{"overall_rating":"2","no_filing_relied_on":true,"no_filing_reason":"QA-F8 re-assessment of the same period"}'::jsonb);
  perform prudential_assessment_transition(a4,'submitted');
  perform set_config('request.jwt.claims', json_build_object('sub',u_rev,'role','authenticated')::text, true);
  perform prudential_assessment_transition(a4,'reviewed');
  perform set_config('request.jwt.claims', json_build_object('sub',u_app,'role','authenticated')::text, true);
  perform prudential_assessment_transition(a4,'approved','QA-F8 same period re-assessed');
  insert into f8(step,result) values ('D15 same period approved again: the re-assessment is current',
    (select string_agg(format('v%s end=%s rating=%s current=%s', version_number, period_end, overall_rating, is_current), ' | ' order by version_number)
       from prudential_risk_of_record where entity_id=ea));
  insert into f8(step,result) values ('D16 exactly one current entry', (select count(*)::text from prudential_risk_of_record where entity_id=ea and is_current));
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  insert into f8(step,result) values ('D17 history (number, period, rating, approved, approver)',
    (select string_agg(format('#%s %s..%s rating=%s approved=%s by=%s current=%s', e->>'version_number', e->>'period_start', e->>'period_end',
        e->>'overall_rating', (e->>'approved_at') is not null, e->>'approved_by_name', e->>'is_current'), ' | ')
       from jsonb_array_elements(prudential_risk_of_record_history(ea)) e));
  j := prudential_entity_state(ea);
  insert into f8(step,result) values ('D18 institution state now',
    (select string_agg(k||'='||coalesce(v,'null'), ', ' order by k) from jsonb_each_text(j) e(k,v) where k ilike '%rating%' or k ilike '%risk_of_record%'));

  ---------------- E. a person recorded as saving the draft is an author ----------------
  perform set_config('request.jwt.claims', json_build_object('sub',u_auth,'role','authenticated')::text, true);
  a := prudential_assessment_create(ea,'2026-10-01','2026-12-31'); a5 := a.id;
  perform set_config('request.jwt.claims', json_build_object('sub',u_app,'role','authenticated')::text, true);
  perform prudential_assessment_save_draft(a5, '{"overall_rating":"2","rationale":"QA-F8 saved by a second officer"}'::jsonb);
  perform set_config('request.jwt.claims', json_build_object('sub',u_rev,'role','authenticated')::text, true);
  perform prudential_component_rating_save(a5,'CAPITAL','2','QA-F8 component saved by a third officer');
  perform set_config('request.jwt.claims', json_build_object('sub',u_auth,'role','authenticated')::text, true);
  perform prudential_assessment_transition(a5,'submitted');
  perform set_config('request.jwt.claims', json_build_object('sub',u_app,'role','authenticated')::text, true);
  begin perform prudential_assessment_transition(a5,'reviewed'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f8(step,result) values ('E1 officer who saved the draft reviews', t);
  perform set_config('request.jwt.claims', json_build_object('sub',u_rev,'role','authenticated')::text, true);
  begin perform prudential_assessment_transition(a5,'reviewed'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f8(step,result) values ('E2 officer who saved a component rating reviews', t);
  insert into f8(step,result) values ('E3 contributors recorded',
    (select count(*)::text||' people' from prudential_assessment_contributors where assessment_id=a5));
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  a := prudential_assessment_transition(a5,'reviewed');
  begin perform prudential_assessment_transition(a5,'approved','QA-F8 administrator reviewed and approves'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f8(step,result) values ('E4 Super Administrator reviews, then tries to approve the same assessment', 'reviewed='||a.status||' | approve: '||t);

  -- version not accepted at approval
  perform set_config('request.jwt.claims', json_build_object('sub',u_auth,'role','authenticated')::text, true);
  a := prudential_assessment_create(ea,'2026-07-01','2026-09-30', fa_draft); a6 := a.id;
  insert into f8(step,result) values ('E5 draft linked to a filing not yet accepted (allowed while drafting)', 'version bound='||(a.return_filing_version_id is not null)::text);
  perform prudential_assessment_save_draft(a6, '{"overall_rating":"3"}'::jsonb);
  perform prudential_assessment_transition(a6,'submitted');
  perform set_config('request.jwt.claims', json_build_object('sub',u_rev,'role','authenticated')::text, true);
  perform prudential_assessment_transition(a6,'reviewed');
  perform set_config('request.jwt.claims', json_build_object('sub',u_app,'role','authenticated')::text, true);
  begin perform prudential_assessment_transition(a6,'approved','QA-F8 approve on an unaccepted filing'); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f8(step,result) values ('E6 approval while the linked filing is not accepted', t);

  ---------------- F. who can read the risk of record ----------------
  insert into f8(step,result) values ('F1 read rule per person',
    format('Super Administrator=%s | author (staff, scope all)=%s | institution user with prudential view and a current link=%s | signed-out=%s',
      prudential_risk_of_record_can_read(u_admin, ea), prudential_risk_of_record_can_read(u_auth, ea),
      prudential_risk_of_record_can_read(u_ent, ea), prudential_risk_of_record_can_read(null, ea)));
  perform set_config('request.jwt.claims', json_build_object('sub',u_ent,'role','authenticated')::text, true);
  begin perform prudential_risk_of_record_history(ea); t := 'NOT REFUSED';
  exception when others then t := sqlstate||' '||sqlerrm; end;
  insert into f8(step,result) values ('F2 institution user asks for the history', t);
  insert into f8(step,result) values ('F3 My Institution profile carries no rating',
    (select coalesce((select 'keys mentioning rating/risk: '||string_agg(k, ', ') from jsonb_object_keys(entity_self_profile(ea)) k
       where k ilike '%rating%' or k ilike '%risk%'), 'no rating or risk key')||' | text contains "risk_of_record"='||(entity_self_profile(ea)::text ilike '%risk_of_record%')::text));
  perform set_config('request.jwt.claims', '', true);

  ---------------- G. starting entries: same rule as publication ----------------
  -- Institution B: two approved assessments written as the trusted backend. The one with the LATER
  -- period end was approved EARLIER; the starting entry must take it (period first, then approval).
  insert into prudential_assessments(id, entity_id, period_start, period_end, status, overall_rating, created_by, approved_by, approved_at)
  values ('f8000000-0000-4000-8000-0000000000e1', eb, '2026-04-01','2026-06-30','approved','4 - Marginal', u_auth, u_app, now() - interval '10 days'),
         ('f8000000-0000-4000-8000-0000000000e2', eb, '2026-01-01','2026-03-31','approved','4', u_auth, u_app, now() - interval '1 day'),
         ('f8000000-0000-4000-8000-0000000000e3', eb, '2026-07-01','2026-09-30','submitted','5', u_auth, null, null);
  update licensees set sector_id='f4000000-0000-4000-8000-000000000051' where id=eb;
  -- the migration's own statement
  INSERT INTO public.prudential_risk_of_record(
    entity_id, version_number, assessment_id, overall_rating, component_ratings, period_start, period_end,
    return_filing_id, return_filing_version_id, evidence, reviewed_by, approved_by, approved_at, is_current, source)
  SELECT x.entity_id, 1, x.id, x.overall_rating, '[]'::jsonb, x.period_start, x.period_end, x.return_filing_id, x.return_filing_version_id,
         jsonb_build_object('note','Created from the assessment approved before the risk of record existed; evidence copied as stored.'),
         x.reviewed_by, x.approved_by, x.approved_at, true, 'backfill'
    FROM (SELECT DISTINCT ON (pa.entity_id) pa.* FROM public.prudential_assessments pa
           WHERE pa.status IN ('approved','closed')
           ORDER BY pa.entity_id, pa.period_end DESC NULLS LAST, pa.approved_at DESC NULLS LAST, pa.created_at DESC) x
   WHERE NOT EXISTS (SELECT 1 FROM public.prudential_risk_of_record r WHERE r.entity_id = x.entity_id);
  insert into f8(step,result) values ('G1 starting entry for an institution with two approved assessments and a newer submitted one',
    (select format('%s row(s): period end=%s rating=%s source=%s current=%s', count(*), max(period_end), max(overall_rating), max(source), bool_and(is_current))
       from prudential_risk_of_record where entity_id=eb));
  perform set_config('request.jwt.claims', json_build_object('sub',u_admin,'role','authenticated')::text, true);
  insert into f8(step,result) values ('G2 institutions list reads the risk of record (B has a newer submitted 5)',
    (select string_agg(format('%s: rating=%s status=%s', entity_name, coalesce(latest_rating,'(none)'), coalesce(latest_rating_status,'(none)')), ' | ' order by entity_name)
       from prudential_entity_universe(null, null, null) where entity_id in (ea, eb)));
  insert into f8(step,result) values ('G3 sector figure counts adverse ratings from the risk of record',
    (select coalesce(string_agg(format('%s: institutions=%s adverse=%s', coalesce(sector_name,'(no sector)'), entity_count, adverse_assessments), ' | '), 'no sector rows')
       from prudential_sector_risk(365) where entity_count > 0));
  perform set_config('request.jwt.claims', '', true);

  ---------------- H. grants and objects ----------------
  insert into f8(step,result) values ('H1 internal routines: signed-in / signed-out / service role',
    format('publish %s/%s/%s | snapshot build %s | bind check %s | is_author %s | contributor record %s',
      has_function_privilege('authenticated','public.prudential_risk_of_record_publish(uuid)','execute'),
      has_function_privilege('anon','public.prudential_risk_of_record_publish(uuid)','execute'),
      has_function_privilege('service_role','public.prudential_risk_of_record_publish(uuid)','execute'),
      has_function_privilege('authenticated','public.prudential_assessment_signal_snapshot_build(uuid,uuid)','execute'),
      has_function_privilege('authenticated','public.prudential_assessment_filing_bind_check(uuid,uuid)','execute'),
      has_function_privilege('authenticated','public.prudential_assessment_is_author(uuid,uuid)','execute'),
      has_function_privilege('authenticated','public.prudential_assessment_contributor_record(uuid)','execute')));
  insert into f8(step,result) values ('H2 readers: signed-in / signed-out',
    format('current %s/%s | history %s/%s | actor role %s/%s',
      has_function_privilege('authenticated','public.prudential_risk_of_record_current(uuid)','execute'),
      has_function_privilege('anon','public.prudential_risk_of_record_current(uuid)','execute'),
      has_function_privilege('authenticated','public.prudential_risk_of_record_history(uuid)','execute'),
      has_function_privilege('anon','public.prudential_risk_of_record_history(uuid)','execute'),
      has_function_privilege('authenticated','public.prudential_assessment_actor_role(uuid)','execute'),
      has_function_privilege('anon','public.prudential_assessment_actor_role(uuid)','execute')));
  insert into f8(step,result) values ('H3 tables: signed-in rights',
    format('risk of record select=%s insert=%s update=%s delete=%s anon select=%s row security=%s | contributors select=%s insert=%s row security=%s rules=%s',
      has_table_privilege('authenticated','public.prudential_risk_of_record','select'),
      has_table_privilege('authenticated','public.prudential_risk_of_record','insert'),
      has_table_privilege('authenticated','public.prudential_risk_of_record','update'),
      has_table_privilege('authenticated','public.prudential_risk_of_record','delete'),
      has_table_privilege('anon','public.prudential_risk_of_record','select'),
      (select relrowsecurity from pg_class where oid='public.prudential_risk_of_record'::regclass),
      has_table_privilege('authenticated','public.prudential_assessment_contributors','select'),
      has_table_privilege('authenticated','public.prudential_assessment_contributors','insert'),
      (select relrowsecurity from pg_class where oid='public.prudential_assessment_contributors'::regclass),
      (select count(*) from pg_policy where polrelid='public.prudential_assessment_contributors'::regclass)));
end $$;
select n, step, result from f8 order by n;
rollback;
