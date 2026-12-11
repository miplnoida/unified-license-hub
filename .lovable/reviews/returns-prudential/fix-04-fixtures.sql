-- Fix 4 of 12: synthetic records for the signed-in browser check. ISOLATED DRAFT DATABASE ONLY.
-- Not part of any migration and never run on acceptance. All names start with QA-F4.
-- Accounts qa-f4-*@qa.olras.invalid were created through the draft's own sign-in service.
\set ON_ERROR_STOP on
begin;
insert into sectors(id,name,regulator_id) values ('f4000000-0000-4000-8000-000000000051','QA-F4 Sector',(select id from regulators order by created_at limit 1));
insert into licensees(id,name,sector_id) values ('f4000000-0000-4000-8000-00000000000e','QA-F4 Institution','f4000000-0000-4000-8000-000000000051');
insert into return_definitions(id,code,name,frequency,status,requires_declaration,due_days_after_period_end)
  values ('f4000000-0000-4000-8000-0000000000d1','QA-F4-Q','QA-F4 Quarterly Return','QUARTERLY','ACTIVE',false,30);
insert into licenses(id,holder_id,license_type,sector_id,status,valid_from)
  values ('f4000000-0000-4000-8000-0000000000f1','f4000000-0000-4000-8000-00000000000e','QA-F4','f4000000-0000-4000-8000-000000000051','active',now()-interval '400 days');
insert into entity_reporting_obligations(id,entity_id,return_definition_id,origin,frequency,effective_from)
  values ('f4000000-0000-4000-8000-0000000000a1','f4000000-0000-4000-8000-00000000000e','f4000000-0000-4000-8000-0000000000d1','AD_HOC','QUARTERLY','2025-01-01');
insert into reporting_periods(id,entity_reporting_obligation_id,period_label,period_start,period_end,due_date,status)
  values ('f4000000-0000-4000-8000-0000000000b2','f4000000-0000-4000-8000-0000000000a1','QA-F4 P2','2026-07-01','2026-09-30', current_date+20,'OPEN');
insert into entity_user_memberships(user_id,entity_id,membership_role_id,status,effective_from)
select u.id, 'f4000000-0000-4000-8000-00000000000e', r.id, 'APPROVED', now()-interval '1 day'
  from (values ('qa-f4-preparer@qa.olras.invalid','PREPARER'),('qa-f4-preparer2@qa.olras.invalid','PREPARER'),
               ('qa-f4-submitter@qa.olras.invalid','FILING_USER'),('qa-f4-viewer@qa.olras.invalid','VIEWER')) m(email,k)
  join auth.users u on u.email=m.email join entity_membership_roles r on r.key=m.k;
update profiles set licensee_id='f4000000-0000-4000-8000-00000000000e', role='licensee_secondary', user_type='secondary'
 where email like 'qa-f4-%@qa.olras.invalid';
update user_roles set role='licensee_secondary' where user_id in (select id from auth.users where email like 'qa-f4-%@qa.olras.invalid');
-- the return is opened and evidence attached through the normal commands, as each user
do $$
declare j jsonb; v uuid; u1 uuid; u2 uuid;
begin
  select id into u1 from auth.users where email='qa-f4-preparer@qa.olras.invalid';
  select id into u2 from auth.users where email='qa-f4-preparer2@qa.olras.invalid';
  perform set_config('request.jwt.claims', json_build_object('sub',u1,'role','authenticated')::text, true);
  j := public.returns_open_filing('f4000000-0000-4000-8000-0000000000b2'); v := (j->>'version_id')::uuid;
  perform public.returns_attach_evidence(v,'QA-F4 own working paper.pdf','qa-f4/own.pdf');
  perform set_config('request.jwt.claims', json_build_object('sub',u2,'role','authenticated')::text, true);
  perform public.returns_attach_evidence(v,'QA-F4 colleague schedule.pdf','qa-f4/colleague.pdf');
  perform set_config('request.jwt.claims', '', true);
  raise notice 'filing %', j->>'filing_id';
end $$;
commit;
