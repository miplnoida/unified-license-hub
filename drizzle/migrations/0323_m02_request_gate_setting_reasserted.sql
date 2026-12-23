ALTER ROLE authenticator SET pgrst.db_pre_request = 'public.second_factor_request_gate';
NOTIFY pgrst, 'reload config';