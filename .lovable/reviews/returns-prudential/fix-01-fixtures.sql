\set ON_ERROR_STOP on
begin;
-- staff personas: internal accounts, no legacy external role
delete from user_roles where user_id in (select id from auth.users where email in ('qa-f1-officer@qa.olras.invalid','qa-f1-viewonly@qa.olras.invalid','qa-f1-prudential@qa.olras.invalid'));
update profiles set user_type='employee', role='analyst' where email in ('qa-f1-officer@qa.olras.invalid','qa-f1-viewonly@qa.olras.invalid','qa-f1-prudential@qa.olras.invalid');
insert into sec_user_roles(user_id, role_id, status, assigned_by)
select u.id, r.id, 'active', '00000000-0000-4000-8000-000000000001'
from (values ('qa-f1-officer@qa.olras.invalid','Returns Officer'),('qa-f1-viewonly@qa.olras.invalid','Read Only'),('qa-f1-prudential@qa.olras.invalid','Prudential Supervisor'),('qa-f1-entity-a@qa.olras.invalid','Licensee Primary User')) x(email, role)
join auth.users u on u.email=x.email join sec_roles r on r.name=x.role;

insert into licensees(id, name) values ('f1000000-0000-4000-8000-00000000000a','QA-F1 Institution A'),('f1000000-0000-4000-8000-00000000000b','QA-F1 Institution B');
insert into entity_user_memberships(user_id, entity_id, membership_role_id, status, effective_from)
select u.id, 'f1000000-0000-4000-8000-00000000000a', r.id, 'APPROVED', now() - interval '1 day'
from auth.users u, entity_membership_roles r where u.email='qa-f1-entity-a@qa.olras.invalid' and r.key='PRIMARY_REPRESENTATIVE';

insert into return_definitions(id, code, name, frequency, status, requires_declaration) values ('f1000000-0000-4000-8000-0000000000d1','QA-F1-RET','QA-F1 Quarterly Return','QUARTERLY','ACTIVE', false);
insert into entity_reporting_obligations(id, entity_id, return_definition_id, origin, frequency) values
 ('f1000000-0000-4000-8000-0000000000a1','f1000000-0000-4000-8000-00000000000a','f1000000-0000-4000-8000-0000000000d1','AD_HOC','QUARTERLY'),
 ('f1000000-0000-4000-8000-0000000000b1','f1000000-0000-4000-8000-00000000000b','f1000000-0000-4000-8000-0000000000d1','AD_HOC','QUARTERLY');
insert into reporting_periods(id, entity_reporting_obligation_id, period_label, period_start, period_end, due_date) values
 ('f1000000-0000-4000-8000-0000000000a2','f1000000-0000-4000-8000-0000000000a1','2026 Q2','2026-04-01','2026-06-30','2026-07-30'),
 ('f1000000-0000-4000-8000-0000000000a3','f1000000-0000-4000-8000-0000000000a1','2026 Q3','2026-07-01','2026-09-30','2026-10-30'),
 ('f1000000-0000-4000-8000-0000000000b2','f1000000-0000-4000-8000-0000000000b1','2026 Q2','2026-04-01','2026-06-30','2026-07-30'),
 ('f1000000-0000-4000-8000-0000000000b3','f1000000-0000-4000-8000-0000000000b1','2026 Q3','2026-07-01','2026-09-30','2026-10-30');
insert into return_filings(id, filing_reference, entity_id, entity_reporting_obligation_id, reporting_period_id, return_definition_id, status, current_version_number) values
 ('f1000000-0000-4000-8000-0000000000a4','QA-F1-A-Q2','f1000000-0000-4000-8000-00000000000a','f1000000-0000-4000-8000-0000000000a1','f1000000-0000-4000-8000-0000000000a2','f1000000-0000-4000-8000-0000000000d1','SUBMITTED',1),
 ('f1000000-0000-4000-8000-0000000000a5','QA-F1-A-Q3','f1000000-0000-4000-8000-00000000000a','f1000000-0000-4000-8000-0000000000a1','f1000000-0000-4000-8000-0000000000a3','f1000000-0000-4000-8000-0000000000d1','DRAFT',1),
 ('f1000000-0000-4000-8000-0000000000b4','QA-F1-B-Q2','f1000000-0000-4000-8000-00000000000b','f1000000-0000-4000-8000-0000000000b1','f1000000-0000-4000-8000-0000000000b2','f1000000-0000-4000-8000-0000000000d1','SUBMITTED',1),
 ('f1000000-0000-4000-8000-0000000000b5','QA-F1-B-Q3','f1000000-0000-4000-8000-00000000000b','f1000000-0000-4000-8000-0000000000b1','f1000000-0000-4000-8000-0000000000b3','f1000000-0000-4000-8000-0000000000d1','DRAFT',1);
insert into return_filing_versions(id, return_filing_id, version_number, status, is_immutable) values
 ('f1000000-0000-4000-8000-0000000000a6','f1000000-0000-4000-8000-0000000000a4',1,'SUBMITTED',true),
 ('f1000000-0000-4000-8000-0000000000a7','f1000000-0000-4000-8000-0000000000a5',1,'DRAFT',false),
 ('f1000000-0000-4000-8000-0000000000b6','f1000000-0000-4000-8000-0000000000b4',1,'SUBMITTED',true),
 ('f1000000-0000-4000-8000-0000000000b7','f1000000-0000-4000-8000-0000000000b5',1,'DRAFT',false);
insert into return_filing_validation_results(return_filing_id, return_filing_version_id, severity, rule_code, scope, message, is_blocking) values
 ('f1000000-0000-4000-8000-0000000000a4','f1000000-0000-4000-8000-0000000000a6','WARNING','QA_F1_STORED','FILING','Stored warning on a sealed version',false);
insert into return_filing_evidence(return_filing_id, return_filing_version_id, entity_id, document_name, storage_path) values
 ('f1000000-0000-4000-8000-0000000000a4','f1000000-0000-4000-8000-0000000000a6','f1000000-0000-4000-8000-00000000000a','QA-F1 A evidence','qa-f1/a.pdf'),
 ('f1000000-0000-4000-8000-0000000000b4','f1000000-0000-4000-8000-0000000000b6','f1000000-0000-4000-8000-00000000000b','QA-F1 B evidence','qa-f1/b.pdf');
insert into return_filing_extensions(entity_id, reporting_period_id, entity_reporting_obligation_id, original_due_date, requested_due_date, reason) values
 ('f1000000-0000-4000-8000-00000000000a','f1000000-0000-4000-8000-0000000000a3','f1000000-0000-4000-8000-0000000000a1','2026-10-30','2026-11-15','QA-F1 A extension'),
 ('f1000000-0000-4000-8000-00000000000b','f1000000-0000-4000-8000-0000000000b3','f1000000-0000-4000-8000-0000000000b1','2026-10-30','2026-11-15','QA-F1 B extension');
insert into return_overdue_events(reporting_period_id, entity_reporting_obligation_id, entity_id, return_definition_id, effective_due_date, as_of_date, days_late) values
 ('f1000000-0000-4000-8000-0000000000a3','f1000000-0000-4000-8000-0000000000a1','f1000000-0000-4000-8000-00000000000a','f1000000-0000-4000-8000-0000000000d1','2026-10-30','2026-11-10',11),
 ('f1000000-0000-4000-8000-0000000000b3','f1000000-0000-4000-8000-0000000000b1','f1000000-0000-4000-8000-00000000000b','f1000000-0000-4000-8000-0000000000d1','2026-10-30','2026-11-10',11);
insert into prudential_assessments(id, entity_id, period_start, period_end, status, overall_rating, created_by)
select 'f1000000-0000-4000-8000-0000000000c1','f1000000-0000-4000-8000-00000000000a','2026-04-01','2026-06-30','draft','2', u.id from auth.users u where u.email='qa-f1-prudential@qa.olras.invalid';
commit;
