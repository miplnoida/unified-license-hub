select 'primary_user_required queue rows', count(*) from notification_event_queue where event_key='license.primary_user_required';
select 'auth users', count(*) from auth.users;
select 'profiles', count(*) from profiles;
select 'pre_license_users', count(*) from pre_license_users;
select 'entity links', count(*) from entity_user_access;
select 'entity memberships', count(*) from entity_user_memberships;
select 'licences', count(*) from licenses;
select 'outbox', task_key, status, attempts, coalesce(last_error,'') from licensing_provisioning_outbox order by task_key;
