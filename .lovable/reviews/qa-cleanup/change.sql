-- E3 controlled QA cleanup. Approved 2026-12-01 10:09 UTC (plan approved 10:1x UTC). One transaction; any count mismatch cancels everything.
-- Contains no password values, tokens or codes. Does not touch: legacy user_roles, sec_roles, sec_role_permissions, outbox row 39d9be4a-..., business records, schedulers, safeguards, qa_identity_registry.
DO $$
DECLARE n int;
  qa uuid[] := ARRAY['c4164d3b-2cd0-4d46-9a72-489d3cb879f6','6350bd7b-1948-4b04-b116-6bf7848eb9e3','632f3404-ab0f-4afa-aaca-dbec8c34fac0','82665743-91b6-487b-a212-b5a347e71b55','3222e52d-572e-4570-ac6c-547a5e4f9655','d608b1e1-b530-4e12-ba8c-bd9bb97d90c9']::uuid[];
  em uuid[] := ARRAY['b8a462ab-fb18-4650-8f6b-5d545afcee51','f1c49a6b-ebbc-4048-a300-4b965d1f6795','183160d1-2c8a-48a5-9569-73cb4bb2cdc1','85207cb8-7b99-4622-814d-4001352bd44a']::uuid[];
  ia uuid[] := ARRAY['7bbeca0d-0827-44f3-bfd4-d7f3fa4a2de9','277057e9-adaf-424f-adea-5add5cc6e3d0','d0242fed-2742-4514-833c-cbb58e7e4da6','52695cf5-9843-484a-b48a-acbf91b3baae','197abe26-3727-4d50-9682-456ef061d324','1360c8ed-2d99-4e03-b3d3-ca2779a94280','7245b6c3-b1d8-4022-906e-a8094198f585','d2fcadc9-08fd-46da-8165-9854593b3f85','970ee741-b789-4cf1-a0d0-f032d5684526','eaafeb1b-abd0-4171-a0a5-a7e3fff9226a','ed41a49c-f2ae-42ef-b591-cc0372cde665','df14a54b-940b-45a4-8649-c6af1fbf0924','a12bbc8f-1dbb-4f3c-a06f-64a76a5d1a16']::uuid[];
  ob uuid[] := ARRAY['3b75227c-13ee-4a67-b070-ea8434d4a07f','035e66c4-8cf7-4e82-bb8d-db0c4ec16ce4','c696536b-ce2c-4824-961f-d64fbe0fc596','1f8836aa-71d0-4ef0-83a4-ea101f2fc554']::uuid[];
  rl uuid[] := ARRAY['55d7673e-b7c1-403e-b161-a4e2ef293575','b764d3ef-b727-4fa8-80e6-ea85f3bf6f51','9debb9ea-d5b2-4f2b-b1a1-1b59a3d43936','61058815-0349-40b8-86fb-c9b179a8cf97','d1001363-e1dc-4914-b314-93170a4fa5b1','6f819e74-9c7e-4d02-b781-eedbf365f8f8','ff42307a-935b-49d9-b16e-cf0293695999','1cb5bab4-3dd6-4b38-8f52-6e0100e0d0f4','4cf5dc43-86df-4b41-a278-d1452073cda3','8ca35f20-a3de-4db0-8325-c0cfc97af8dc','ca2ddbfc-7646-45fa-87e0-38d805a3ff41','72b1c3ed-7749-480d-a8ef-978ef8cf7c54','765bc34d-e74e-418e-a849-b2f70808641f','560a8646-4c22-4ab7-92a4-0359feb1c376','bea57d7d-11e9-497f-a791-52fad2a61058','7183dd20-083e-4f7e-9575-e11464b56337','ac5c40d2-75bf-4b33-9aa2-ff45a2a52d17','d54917ff-f9f4-4b83-b9fc-eb22006afc9b']::uuid[];
BEGIN
  -- scope guards
  SELECT count(*) INTO n FROM auth.users WHERE id = ANY(qa) AND lower(email) LIKE '%@qa.olras.invalid';
  IF n <> 6 THEN RAISE EXCEPTION 'scope: qa accounts % <> 6', n; END IF;
  SELECT count(*) INTO n FROM auth.users WHERE lower(email) LIKE '%@qa.olras.invalid';
  IF n <> 6 THEN RAISE EXCEPTION 'scope: qa-domain accounts % <> 6', n; END IF;
  SELECT count(*) INTO n FROM public.sec_user_roles WHERE user_id = ANY(qa);
  IF n <> 18 THEN RAISE EXCEPTION 'scope: role rows % <> 18', n; END IF;
  -- lock notification rows against workers (fails immediately if a worker holds one)
  PERFORM 1 FROM public.notification_dispatch_log WHERE id = ANY(em || ia) FOR UPDATE NOWAIT;
  PERFORM 1 FROM public.notification_outbox WHERE id = ANY(ob) FOR UPDATE NOWAIT;

  UPDATE public.notification_dispatch_log SET status='skipped', error='qa_cleanup_cancelled', next_attempt_at=NULL, claimed_at=NULL, claimed_by=NULL, last_attempt_at=now()
   WHERE id = ANY(em) AND channel='email' AND status='failed' AND claimed_at IS NULL AND event_key='payment.received';
  GET DIAGNOSTICS n = ROW_COUNT; IF n <> 4 THEN RAISE EXCEPTION 'payment emails % <> 4', n; END IF;

  UPDATE public.notification_dispatch_log SET status='skipped', error='qa_cleanup_cancelled', next_attempt_at=NULL, claimed_at=NULL, claimed_by=NULL, last_attempt_at=now()
   WHERE id = ANY(ia) AND channel='in_app' AND status='failed' AND claimed_at IS NULL AND event_key IN ('payment.received','license.renewal_requested');
  GET DIAGNOSTICS n = ROW_COUNT; IF n <> 13 THEN RAISE EXCEPTION 'in-app rows % <> 13', n; END IF;

  UPDATE public.notification_outbox SET status='dead', last_error='qa_cleanup_cancelled', claimed_at=NULL, claimed_by=NULL
   WHERE id = ANY(ob) AND channel='in_app' AND status='pending' AND claimed_at IS NULL AND recipient_email IS NULL;
  GET DIAGNOSTICS n = ROW_COUNT; IF n <> 4 THEN RAISE EXCEPTION 'outbox rows % <> 4', n; END IF;

  UPDATE public.qa_otp_capture_settings SET enabled=false, updated_at=now() WHERE id AND enabled;
  GET DIAGNOSTICS n = ROW_COUNT; IF n <> 1 THEN RAISE EXCEPTION 'capture switch % <> 1', n; END IF;
  UPDATE public.otp_verifications SET expires_at=now() WHERE lower(user_email) LIKE '%@qa.olras.invalid' AND verified_at IS NULL AND expires_at > now();
  UPDATE public.qa_registration_otp_capture SET expires_at=now() WHERE expires_at > now();

  DELETE FROM public.sec_user_roles WHERE id = ANY(rl) AND user_id = ANY(qa);
  GET DIAGNOSTICS n = ROW_COUNT; IF n <> 18 THEN RAISE EXCEPTION 'role rows % <> 18', n; END IF;

  DELETE FROM public.entity_supervision_assignments WHERE id IN ('e3b20000-0000-4000-8000-000000000001','e3b20000-0000-4000-8000-000000000002')
     AND entity_id='c25f633d-2b01-4e80-9b7d-0aa5a48c6402' AND supervisor_id = ANY(qa);
  GET DIAGNOSTICS n = ROW_COUNT; IF n <> 2 THEN RAISE EXCEPTION 'supervisory assignments % <> 2', n; END IF;

  UPDATE public.profiles SET status='inactive', updated_at=now() WHERE id = ANY(qa) AND status='active';
  GET DIAGNOSTICS n = ROW_COUNT; IF n <> 5 THEN RAISE EXCEPTION 'profiles % <> 5 (qa-e3-reg1 has no profile row)', n; END IF;

  UPDATE auth.users SET banned_until = now() + interval '100 years',
         encrypted_password = extensions.crypt(gen_random_uuid()::text || gen_random_uuid()::text, extensions.gen_salt('bf', 10)),
         updated_at = now()
   WHERE id = ANY(qa);
  GET DIAGNOSTICS n = ROW_COUNT; IF n <> 6 THEN RAISE EXCEPTION 'accounts % <> 6', n; END IF;

  DELETE FROM auth.sessions WHERE user_id = ANY(qa);
  GET DIAGNOSTICS n = ROW_COUNT; IF n <> 289 THEN RAISE EXCEPTION 'sessions % <> 289', n; END IF;
  DELETE FROM auth.refresh_tokens WHERE user_id = ANY(SELECT unnest(qa)::text);
END $$;
