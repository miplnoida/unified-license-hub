-- Owner-run, read-only rule regressions. The same ten cases ran transactionally
-- against the real function in migration 0192; internal helpers are not browser RPCs.
DO $$ DECLARE r record; BEGIN
  FOR r IN SELECT * FROM (VALUES
    (false,false,false,NULL::text,NULL::integer,false,'NOT_REQUIRED'),
    (true,true,true,'fit',0,true,'APPROVED'),
    (true,true,true,'conditional_cleared',0,true,'APPROVED'),
    (true,false,true,'fit',0,true,'PENDING'),
    (true,true,false,'fit',0,true,'PENDING'),
    (true,true,true,'rejected',0,true,'PENDING'),
    (true,true,true,'fit',1,true,'PENDING'),
    (true,true,true,'fit',0,false,'PENDING'),
    (true,true,true,NULL::text,0,true,'PENDING'),
    (true,true,true,'fit',NULL::integer,true,'PENDING'))
    AS t(requires_fp,scope_matches,is_current,outcome,outstanding,in_force,expected)
  LOOP
    IF public.post_license_appointment_approval_label(r.requires_fp,r.scope_matches,
      r.is_current,r.outcome,r.outstanding,r.in_force) IS DISTINCT FROM r.expected THEN
      RAISE EXCEPTION 'Appointment approval regression failed: %', row_to_json(r);
    END IF;
  END LOOP;
END $$;