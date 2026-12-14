select 'pre_license_users', to_jsonb(p) - 'updated_at' - 'last_login_at' - 'last_sign_in_at' from pre_license_users p where p.email='agnes.joseph@qa.olras.invalid';
select 'profiles rows', count(*) from profiles where email='agnes.joseph@qa.olras.invalid';
select 'user_roles', coalesce(string_agg(role::text, ',' order by role::text),'(none)') from user_roles where user_id=(select id from auth.users where email='agnes.joseph@qa.olras.invalid');
select 'sec_user_roles', coalesce(string_agg(r.key, ',' order by r.key),'(none)') from sec_user_roles s join sec_roles r on r.id=s.role_id where s.user_id=(select id from auth.users where email='agnes.joseph@qa.olras.invalid');
select 'entity_user_access', count(*) from entity_user_access where user_id=(select id from auth.users where email='agnes.joseph@qa.olras.invalid');
select 'entity_user_memberships', count(*) from entity_user_memberships where user_id=(select id from auth.users where email='agnes.joseph@qa.olras.invalid');
select 'auth', (raw_user_meta_data->>'role'), (raw_user_meta_data->>'user_type'), (raw_app_meta_data - 'providers' - 'provider')::text from auth.users where email='agnes.joseph@qa.olras.invalid';
