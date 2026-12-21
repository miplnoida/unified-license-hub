-- DEF-E3-126 (continued): list routines joined the institution through its first-licence pointer
-- only. They now use the same resolver as 0164. Display joins only; no access rule is changed here.
DO $mig$
DECLARE
  r record;
  d text;
  n text;
BEGIN
  FOR r IN
    SELECT p.oid, p.proname
      FROM pg_proc p
     WHERE p.pronamespace = 'public'::regnamespace
       AND p.proname IN ('license_lifecycle_work_queue','license_register_page','get_application_list_page')
  LOOP
    d := pg_get_functiondef(r.oid);
    n := regexp_replace(d,
           'LEFT JOIN public\.licensees ([a-z]+) ON \1\.license_id = ([a-z]+)\.id',
           'LEFT JOIN public.licensees \1 ON \1.id = public.entity_for_license(\2.id)', 'g');
    IF n = d THEN
      RAISE EXCEPTION 'institution join not found in %', r.proname;
    END IF;
    EXECUTE n;
  END LOOP;
END
$mig$;