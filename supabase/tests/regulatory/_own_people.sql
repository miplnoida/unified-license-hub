-- Shared by the rollback-only tests: copies of invented draft staff, under regulators and sectors made for the test,
-- so the tests never touch the practice journeys' people, applications or responsibilities.
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
CREATE FUNCTION pg_temp.clone_person(src uuid,reg uuid,label text) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE n uuid:=gen_random_uuid(); m text:=label||'-'||left(n::text,8)||'@qa.olras.invalid';
BEGIN
 INSERT INTO auth.users(instance_id,id,aud,role,email,encrypted_password,email_confirmed_at,created_at,updated_at,raw_app_meta_data,raw_user_meta_data,confirmation_token,recovery_token,email_change,email_change_token_new)
  SELECT instance_id,n,aud,role,m,encrypted_password,email_confirmed_at,created_at,updated_at,raw_app_meta_data,raw_user_meta_data||jsonb_build_object('full_name',label),'','','','' FROM auth.users WHERE id=src;
 INSERT INTO public.user_roles(user_id,role) SELECT n,role FROM public.user_roles WHERE user_id=src ON CONFLICT DO NOTHING;
 UPDATE public.profiles t SET regulator_id=reg,role=s.role,user_type=s.user_type,status='active',full_name=label FROM public.profiles s WHERE s.id=src AND t.id=n;
 INSERT INTO public.sec_user_roles(user_id,role_id,status,assigned_by) SELECT n,role_id,'active','00000000-0000-4000-8000-000000000001' FROM public.sec_user_roles WHERE user_id=src AND status='active' ON CONFLICT DO NOTHING;
 INSERT INTO public.user_dynamic_roles(user_id,role_id) SELECT n,role_id FROM public.user_dynamic_roles WHERE user_id=src ON CONFLICT DO NOTHING;
 IF NOT EXISTS(SELECT 1 FROM public.user_roles WHERE user_id=src AND role='applicant') THEN DELETE FROM public.user_roles WHERE user_id=n AND role='applicant'; END IF;
 RETURN n;
END $$;
CREATE FUNCTION pg_temp.own_regulator(label text) RETURNS uuid LANGUAGE sql AS $$ INSERT INTO public.regulators(name,code) VALUES(label,'T-'||left(gen_random_uuid()::text,8)) RETURNING id $$;
CREATE FUNCTION pg_temp.own_sector(label text,reg uuid) RETURNS uuid LANGUAGE sql AS $$ INSERT INTO public.sectors(name,status,regulator_id) VALUES(label||' '||left(gen_random_uuid()::text,8),'active',reg) RETURNING id $$;
