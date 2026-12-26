-- OLRAS staff impact check. READ ONLY: every statement is a SELECT; nothing is changed.
-- Run each numbered statement on its own in the live app's SQL view, before and after the assignments.

-- 1. Staff impact: applications and licences each person can reach before and after acceptance.
--    Based on each person's regulator and responsibilities as recorded right now; sector lists are not applied, so a person limited to some sectors sees fewer.
with staff as (
 select p.id,p.email,p.regulator_id home,p.status,
  (p.id in (select user_id from qa_identity_registry) or p.email ilike '%@qa.olras.invalid') qa,
  exists(select 1 from user_roles u where u.user_id=p.id and u.role::text='super_admin') sa,
  exists(select 1 from user_roles u where u.user_id=p.id and u.role::text in ('applicant','pre_licensee','licensee_primary','licensee_secondary')) ext
 from profiles p where exists(select 1 from user_roles ur where ur.user_id=p.id and ur.role::text in ('super_admin','admin','supervisor','licensing_officer','analyst','legal_compliance','developer'))
  or exists(select 1 from user_dynamic_roles d join roles r on r.id=d.role_id where d.user_id=p.id and (r.role_type='internal' or r.system_role in ('super_admin','admin','supervisor','licensing_officer','analyst','legal_compliance','developer')))
  or p.role in ('super_admin','admin','supervisor','licensing_officer','analyst','legal_compliance','developer') or p.user_type='employee'),
roles_now as (select ur.user_id,ro.id role_id,ro.name from sec_user_roles ur join sec_roles ro on ro.id=ur.role_id and coalesce(ro.status,'active')='active'
  where coalesce(ur.status,'active')='active' and (ur.effective_from is null or ur.effective_from<=now()) and (ur.effective_until is null or ur.effective_until>=now())),
perms as (select distinct rn.user_id,m.key module,pe.key action from roles_now rn join sec_role_permissions rp on rp.role_id=rn.role_id join sec_permissions pe on pe.id=rp.permission_id join sec_modules m on m.id=pe.module_id),
regs as (select s.id user_id,s.home r from staff s where s.home is not null
 union select sp.user_id,sp.regulator_id from staff_portfolios sp left join regulatory_functions f on f.id=sp.regulatory_function_id where sp.status='active' and sp.effective_from<=now() and (sp.effective_to is null or sp.effective_to>now()) and sp.regulator_id is not null and (sp.regulatory_function_id is null or f.module_key='license_management')
 union select rn.user_id,v.value_id from roles_now rn join sec_role_scopes rs on rs.role_id=rn.role_id join sec_modules m on m.id=rs.module_id and m.key='application_management' join sec_scope_types st on st.id=rs.scope_type_id and st.key='regulator' join sec_role_scope_values v on v.role_scope_id=rs.id where v.value_id is not null),
app as (select a.id,a.assigned_to,a.status,coalesce(a.regulator_id,l.regulator_id,s.regulator_id,
   (select case when count(distinct t.regulator_id)=1 then min(t.regulator_id::text)::uuid end from form_versions fv join form_templates t on t.id=fv.template_id where t.regulator_id is not null and (fv.id=a.form_version_id or fv.id in (select q.version_id from application_form_versions q where q.application_id=a.id and q.status='active'))),
   (select w.regulator_id from approval_workflows w where w.id=a.workflow_id)) reg
  from applications a left join lateral (select * from licenses x where x.application_id=a.id order by created_at desc nulls last,id limit 1) l on true
  left join licensees e on e.id=a.entity_id left join sectors s on s.id::text=coalesce(a.data->>'sector_id',l.sector_id::text,e.sector_id::text)),
lic as (select l.id,coalesce(l.regulator_id,(select app.reg from app where app.id=l.application_id),s.regulator_id) reg from licenses l left join sectors s on s.id=l.sector_id)
select s.qa test_account,s.status,s.sa super_admin,(select p.full_name from profiles p where p.id=s.id) staff_member,(select string_agg(distinct name,', ') from roles_now rn where rn.user_id=s.id) roles,
 (select string_agg(r2.name,', ') from regs g join regulators r2 on r2.id=g.r where g.user_id=s.id) regulators_after,
 v.app_view, case when s.sa or v.app_view then (select count(*) from app) else 0 end apps_before,
 case when s.sa then (select count(*) from app) when v.app_view then (select count(*) from app where reg in (select r from regs g where g.user_id=s.id)) else 0 end apps_after,
 case when s.sa or v.lic_view then (select count(*) from lic) else 0 end lic_before,
 case when s.sa or (v.lic_view and v.open_rec) then (select count(*) from lic) when v.lic_view then (select count(*) from lic where reg in (select r from regs g where g.user_id=s.id)) else 0 end lic_after,
 (select count(*) from app where app.assigned_to=s.id and app.status not in ('approved','rejected','withdrawn','cancelled','draft') and not s.sa and (app.reg is null or app.reg not in (select r from regs g where g.user_id=s.id))) open_assigned_lost
from staff s cross join lateral (select exists(select 1 from perms p where p.user_id=s.id and module='application_management' and action in ('view','view_all_entities')) app_view,
  exists(select 1 from perms p where p.user_id=s.id and module='license_management' and action='view') lic_view,
  exists(select 1 from perms p where p.user_id=s.id and ((module in('licensee_management','license_management') and action='view_all_entities') or (module='aml_supervision' and action='view'))) open_rec) v
order by test_account,super_admin,staff_member;

-- 2. Records only a Super Administrator could work on after acceptance.
with licr as (select l.id,coalesce(l.regulator_id,a.regulator_id,s.regulator_id,(select s2.regulator_id from sectors s2 where s2.id::text=a.data->>'sector_id'),(select w.regulator_id from approval_workflows w where w.id=a.workflow_id)) reg from licenses l left join applications a on a.id=l.application_id left join sectors s on s.id=l.sector_id),
er as (select e.id entity_id,s.regulator_id r from licensees e join sectors s on s.id=e.sector_id where s.regulator_id is not null
 union select entity_id,regulator_id from entity_supervision_assignments where regulator_id is not null and lower(coalesce(status,'active')) in('active','current','primary')
 union select o.entity_id,d.regulator_id from entity_reporting_obligations o join return_definitions d on d.id=o.return_definition_id where d.regulator_id is not null
 union select e.id,licr.reg from licensees e join licr on licr.id=e.license_id where licr.reg is not null
 union select x.entity_id,licr.reg from entity_licenses x join licr on licr.id=x.license_id where licr.reg is not null),
rec as (select 'institution' k,id,array(select r from er where er.entity_id=licensees.id) regs from licensees
 union all select 'licence',id,array_remove(array[reg],null) from licr
 union all select 'return (new)',f.id,coalesce(nullif(array_remove(array[f.regulator_id],null),'{}'),array(select r from er where er.entity_id=f.entity_id)) from return_filings f
 union all select 'return (older)',f.id,array(select r from er where er.entity_id=coalesce(f.on_behalf_of_licensee_id,f.entity_id)) from returns_filed f
 union all select 'examination',f.id,coalesce(nullif(array_remove(array[f.regulator_id],null),'{}'),array(select r from er where er.entity_id=f.entity_id)) from examinations f
 union all select 'assessment (non-AML)',f.id,coalesce(nullif(array_remove(array[f.regulator_id],null),'{}'),array(select r from er where er.entity_id=f.entity_id)) from supervisory_assessment f where domain_code not like 'AML%'
 union all select 'finding (non-AML)',f.id,coalesce(nullif(array_remove(array[f.regulator_id],null),'{}'),array(select r from er where er.entity_id=f.entity_id)) from supervisory_finding f where domain_code not like 'AML%'
 union all select 'supervision plan (non-AML)',f.id,array_remove(array[f.regulator_id],null)||array(select r from er where er.entity_id=any(f.entity_ids)) from supervisory_plan f where coalesce(domain_code,'') not like 'AML%'
 union all select 'supervisory matter (non-AML)',f.id,array_remove(array[f.regulator_id],null)||array(select r from er where er.entity_id=any(f.entity_ids)) from supervisory_attention f where coalesce(domain_code,'') not like 'AML%'
 union all select 'intervention (non-AML)',f.id,coalesce(nullif(array_remove(array[f.regulator_id],null),'{}'),array(select r from er where er.entity_id=f.licensee_id)) from supervisory_intervention f where coalesce(domain_code,'') not like 'AML%'
 union all select 'complaint',f.id,coalesce(nullif(array_remove(array[f.regulator_id],null),'{}'),array(select r from er where er.entity_id=f.licensee_id)) from complaints f
 union all select 'fit & proper',f.id,coalesce(nullif(array_remove(array[f.regulator_id],null),'{}'),array(select r from er where er.entity_id=f.licensee_id)) from fp_assessments f)
 select k as record_type,count(*) total,
 count(*) filter (where regs='{}') no_regulator_super_admin_only,
 count(*) filter (where regs<>'{}' and not exists(select 1 from profiles p where p.user_type='employee' and p.status='active' and p.regulator_id=any(regs) and p.id not in (select user_id from qa_identity_registry) and not exists(select 1 from user_roles u where u.user_id=p.id and u.role::text='super_admin'))
   and not exists(select 1 from staff_portfolios sp where sp.regulator_id=any(regs) and sp.status='active' and sp.effective_from<=now() and (sp.effective_to is null or sp.effective_to>now()) and sp.user_id not in (select user_id from qa_identity_registry))) no_real_officer_super_admin_only
 from rec group by 1 order by 1;

-- 3. Licences whose regulator cannot be worked out, with the linked application and institution.
select l.license_number,l.status,l.license_type,a.application_number linked_application,
 (select string_agg(e.name,'; ') from licensees e where e.license_id=l.id or e.id in (select x.entity_id from entity_licenses x where x.license_id=l.id)) institution
from licenses l left join applications a on a.id=l.application_id left join sectors s on s.id=l.sector_id
where coalesce(l.regulator_id,a.regulator_id,s.regulator_id,(select s2.regulator_id from sectors s2 where s2.id::text=a.data->>'sector_id'),(select w.regulator_id from approval_workflows w where w.id=a.workflow_id)) is null order by 1;

-- 4. Current regulator and responsibilities of real staff. Run again after the assignments to confirm them.
select p.full_name staff_member,r.name home_regulator,coalesce(f.name,'All areas') area_of_work,r2.name responsibility_regulator,coalesce(sc.name,'All sectors') sector,sp.status
from profiles p left join regulators r on r.id=p.regulator_id left join staff_portfolios sp on sp.user_id=p.id left join regulatory_functions f on f.id=sp.regulatory_function_id left join regulators r2 on r2.id=sp.regulator_id
left join staff_portfolio_scopes c on c.portfolio_id=sp.id left join sectors sc on sc.id=c.sector_id
where p.user_type='employee' and p.status='active' and p.id not in (select user_id from qa_identity_registry) and p.email not ilike '%@qa.olras.invalid' order by 1,4,5;
