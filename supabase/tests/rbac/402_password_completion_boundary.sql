-- Run on an isolated release candidate with 0432 active, not the compatibility-staged development database.
BEGIN;
SELECT plan(8);
INSERT INTO auth.users(id,email,role,raw_user_meta_data,email_confirmed_at)
VALUES ('00000000-0000-4000-8000-000000004321','password-boundary@qa.olras.invalid','authenticated','{}',now());
INSERT INTO public.profiles(id,email,full_name,status,role,user_type,force_password_change,two_factor_enabled)
VALUES ('00000000-0000-4000-8000-000000004321','password-boundary@qa.olras.invalid','Password Boundary Officer','active','analyst','employee',true,false)
ON CONFLICT(id) DO UPDATE SET force_password_change=true,two_factor_enabled=false,status='active';
INSERT INTO public.auth_app_sessions(session_id,user_id)
VALUES ('00000000-0000-4000-8000-000000004322','00000000-0000-4000-8000-000000004321');
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000004321","role":"authenticated","session_id":"00000000-0000-4000-8000-000000004322"}',true);
SELECT is(public.second_factor_satisfied(),false,'required password change blocks protected work');
SELECT is(public.password_change_session_allowed(),true,'admitted unlocked session may complete password change only');
SELECT throws_ok($$SELECT set_config('request.path','/applications',true); SELECT public.second_factor_request_gate();$$,'42501','PASSWORD_CHANGE_REQUIRED','protected REST work reports the actual missing password change');
-- Only the fixture administrator changes account state, never the acting user.
SELECT set_config('request.jwt.claims','{}',true);
UPDATE public.profiles SET two_factor_enabled=true WHERE id='00000000-0000-4000-8000-000000004321';
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000004321","role":"authenticated","session_id":"00000000-0000-4000-8000-000000004322"}',true);
SELECT is(public.password_change_session_allowed(),false,'password completion does not bypass required second factor');
SELECT set_config('request.jwt.claims','{}',true);
INSERT INTO public.auth_second_factor_sessions(session_id,user_id,otp_id,expires_at)
VALUES ('00000000-0000-4000-8000-000000004322','00000000-0000-4000-8000-000000004321','00000000-0000-4000-8000-000000004323',now()+interval '10 minutes');
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000004321","role":"authenticated","session_id":"00000000-0000-4000-8000-000000004322"}',true);
SELECT is(public.password_change_session_allowed(),true,'passed second factor permits limited completion');
SELECT is(public.second_factor_satisfied(),false,'passed second factor alone never clears required password change');
SELECT set_config('request.jwt.claims','{}',true);
UPDATE public.profiles SET force_password_change=false WHERE id='00000000-0000-4000-8000-000000004321';
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000004321","role":"authenticated","session_id":"00000000-0000-4000-8000-000000004322"}',true);
SELECT is(public.second_factor_satisfied(),true,'saved password and passed code restore protected access');
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000004321","role":"authenticated","session_id":"00000000-0000-4000-8000-000000004324"}',true);
SELECT is(public.password_change_session_allowed(),false,'direct unadmitted session cannot use the completion exception');
SELECT * FROM finish();
ROLLBACK;