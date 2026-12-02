-- S1b verification. Every statement runs inside one DO block that ends with RAISE EXCEPTION,
-- so the whole transaction is rolled back and nothing is kept. Results are returned in the message.
DO $t$
DECLARE
  analyst uuid := '8adaeb3d-6efe-4efb-a716-482fb46ecdb7';
  officer uuid := '2a300cbb-81a2-4d18-8409-6840dc462876';
  approver uuid := '117aeb12-1313-46e1-a809-6e6e89c8f165';
  applicant uuid := '3222e52d-572e-4570-ac6c-547a5e4f9655';
  qa_entity uuid := 'c25f633d-2b01-4e80-9b7d-0aa5a48c6402';
  reg uuid := 'ca6e0616-55a9-48e7-8652-2b19536afb8a';
  analyst_role uuid := '53d2b0ac-d874-4a71-90a3-833b40c3e7f0';
  super uuid;
  res jsonb := '[]'::jsonb;
  n int; r text; q text; label text; v text;
  tests text[][] := ARRAY[
    ['analyst','own role',            'UPDATE public.profiles SET role = ''admin'' WHERE id = ''8adaeb3d-6efe-4efb-a716-482fb46ecdb7'''],
    ['analyst','own account type',    'UPDATE public.profiles SET user_type = ''primary'' WHERE id = ''8adaeb3d-6efe-4efb-a716-482fb46ecdb7'''],
    ['analyst','own institution',     'UPDATE public.profiles SET licensee_id = ''c25f633d-2b01-4e80-9b7d-0aa5a48c6402'' WHERE id = ''8adaeb3d-6efe-4efb-a716-482fb46ecdb7'''],
    ['analyst','own regulator',       'UPDATE public.profiles SET regulator_id = ''ca6e0616-55a9-48e7-8652-2b19536afb8a'' WHERE id = ''8adaeb3d-6efe-4efb-a716-482fb46ecdb7'''],
    ['analyst','own status',          'UPDATE public.profiles SET status = ''inactive'' WHERE id = ''8adaeb3d-6efe-4efb-a716-482fb46ecdb7'''],
    ['analyst','own email',           'UPDATE public.profiles SET email = ''changed@qa.olras.invalid'' WHERE id = ''8adaeb3d-6efe-4efb-a716-482fb46ecdb7'''],
    ['analyst','own role link',       'UPDATE public.profiles SET role_id = ''745d7e65-6d87-4014-9b7f-0cc9d07d0054'' WHERE id = ''8adaeb3d-6efe-4efb-a716-482fb46ecdb7'''],
    ['analyst','own password-change requirement', 'UPDATE public.profiles SET force_password_change = false WHERE id = ''8adaeb3d-6efe-4efb-a716-482fb46ecdb7'''],
    ['analyst','own profile id',      'UPDATE public.profiles SET id = gen_random_uuid() WHERE id = ''8adaeb3d-6efe-4efb-a716-482fb46ecdb7'''],
    ['analyst','insert a profile row','INSERT INTO public.profiles (id, full_name, email) VALUES (gen_random_uuid(), ''QA Insert Check'', ''insert-check@qa.olras.invalid'')'],
    ['analyst','own name, phone, photo, department, bio', 'UPDATE public.profiles SET full_name = full_name || '' '', phone = ''0000'', avatar_url = null, department = ''QA'', bio = ''QA'' WHERE id = ''8adaeb3d-6efe-4efb-a716-482fb46ecdb7'''],
    ['analyst','another account name','UPDATE public.profiles SET full_name = ''Changed'' WHERE id = ''2a300cbb-81a2-4d18-8409-6840dc462876'''],
    ['analyst','another account role','UPDATE public.profiles SET role = ''admin'' WHERE id = ''2a300cbb-81a2-4d18-8409-6840dc462876'''],
    ['approver','another account role',     'UPDATE public.profiles SET role = ''admin'' WHERE id = ''2a300cbb-81a2-4d18-8409-6840dc462876'''],
    ['approver','another account regulator','UPDATE public.profiles SET regulator_id = ''ca6e0616-55a9-48e7-8652-2b19536afb8a'' WHERE id = ''2a300cbb-81a2-4d18-8409-6840dc462876'''],
    ['approver','another account password-change requirement','UPDATE public.profiles SET force_password_change = false WHERE id = ''2a300cbb-81a2-4d18-8409-6840dc462876'''],
    ['approver','another account name',     'UPDATE public.profiles SET full_name = full_name || '' '' WHERE id = ''2a300cbb-81a2-4d18-8409-6840dc462876'''],
    ['super','another account regulator',   'UPDATE public.profiles SET regulator_id = ''ca6e0616-55a9-48e7-8652-2b19536afb8a'' WHERE id = ''2a300cbb-81a2-4d18-8409-6840dc462876'''],
    ['anon','another account role',         'UPDATE public.profiles SET role = ''admin'' WHERE id = ''2a300cbb-81a2-4d18-8409-6840dc462876''']
  ];
  i int; actor uuid;
BEGIN
  SELECT ur.user_id INTO super FROM public.user_roles ur WHERE ur.role = 'super_admin' ORDER BY ur.user_id LIMIT 1;
  FOR i IN 1 .. array_length(tests, 1) LOOP
    label := tests[i][1] || ': ' || tests[i][2]; q := tests[i][3];
    actor := CASE tests[i][1] WHEN 'analyst' THEN analyst WHEN 'approver' THEN approver WHEN 'super' THEN super ELSE NULL END;
    BEGIN
      IF actor IS NULL THEN
        PERFORM set_config('request.jwt.claims', '{"role":"anon"}', true);
        PERFORM set_config('request.jwt.claim.sub', '', true);
        SET LOCAL ROLE anon;
      ELSE
        PERFORM set_config('request.jwt.claims', json_build_object('sub', actor, 'role', 'authenticated')::text, true);
        PERFORM set_config('request.jwt.claim.sub', actor::text, true);
        SET LOCAL ROLE authenticated;
      END IF;
      EXECUTE q; GET DIAGNOSTICS n = ROW_COUNT;
      r := 'ALLOWED rows=' || n;
    EXCEPTION WHEN OTHERS THEN
      r := 'REFUSED ' || SQLSTATE || ' ' || SQLERRM;
    END;
    RESET ROLE;
    res := res || jsonb_build_object('t', label, 'r', r);
  END LOOP;

  -- Existing authorised administration commands (run as the signed-in actor).
  BEGIN
    PERFORM set_config('request.jwt.claims', json_build_object('sub', super, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', super::text, true);
    SET LOCAL ROLE authenticated;
    PERFORM public.sec_assign_user_roles(officer, ARRAY[analyst_role]);
    RESET ROLE;
    SELECT role_id::text INTO v FROM public.profiles WHERE id = officer;
    r := 'profile role link now ' || v || (CASE WHEN v = analyst_role::text THEN ' (UPDATED)' ELSE ' (NOT UPDATED)' END);
  EXCEPTION WHEN OTHERS THEN RESET ROLE; r := 'ERROR ' || SQLSTATE || ' ' || SQLERRM; END;
  res := res || jsonb_build_object('t', 'super: sec_assign_user_roles on QA officer', 'r', r);

  BEGIN
    PERFORM set_config('request.jwt.claims', json_build_object('sub', approver, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', approver::text, true);
    SET LOCAL ROLE authenticated;
    v := public.assign_primary_user(qa_entity, applicant)::text;
    RESET ROLE;
    SELECT v || ' | profile role=' || role || ' type=' || user_type || ' institution=' || coalesce(licensee_id::text,'null') INTO r FROM public.profiles WHERE id = applicant;
  EXCEPTION WHEN OTHERS THEN RESET ROLE; r := 'ERROR ' || SQLSTATE || ' ' || SQLERRM; END;
  res := res || jsonb_build_object('t', 'built-in admin: assign_primary_user on QA entity', 'r', r);

  RAISE EXCEPTION 'S1B_TEST_RESULTS_ROLLED_BACK %', res::text;
END $t$;
