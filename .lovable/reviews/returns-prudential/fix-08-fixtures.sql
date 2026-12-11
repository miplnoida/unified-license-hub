-- Fix 8 of 12 - synthetic fixtures for the browser check. ISOLATED DRAFT DATABASE ONLY.
-- Not part of the migration; never run against the app. Builds on the Fix 1 fixtures
-- (QA-F1 Institution A, QA-F1 personas, draft assessment f1..c1). Repeat-safe.
--  * the QA-F1 prudential supervisor (author) can open every institution's prudential records
--  * the QA-F1 returns officer (reviewer) gets prudential view and workflow action, scope "all"
-- The approver in the browser journey is the draft's invented Super Administrator.
insert into public.sec_role_permissions(role_id, permission_id)
select r.id, p.id from public.sec_roles r, public.sec_permissions p
  join public.sec_modules m on m.id = p.module_id
 where m.key = 'prudential_supervision'
   and ((r.name = 'Prudential Supervisor' and p.key = 'view_all_entities')
     or (r.name = 'Returns Officer' and p.key in ('view', 'view_all_entities', 'workflow_action')))
on conflict do nothing;
insert into public.sec_role_scopes(role_id, module_id, scope_type_id)
select r.id, m.id, st.id from public.sec_roles r, public.sec_modules m, public.sec_scope_types st
 where r.name = 'Returns Officer' and m.key = 'prudential_supervision' and st.key = 'all'
   and not exists (select 1 from public.sec_role_scopes x where x.role_id = r.id and x.module_id = m.id);
