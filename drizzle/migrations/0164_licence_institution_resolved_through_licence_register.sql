-- DEF-E3-126: an institution row points at its first licence only (licensees.license_id).
-- Routines that looked the institution up that way found nothing for a second or later
-- licence. They now use the existing resolver public.entity_for_license (licence register
-- first, first-licence pointer as fallback). Each routine is re-created from its current
-- definition with only that lookup changed.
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
       AND p.proname IN ('auto_seed_supervisory_plan_from_license','can_read_license',
                         'license_apply_due_status_change','license_case','license_lifecycle_action',
                         'license_matter_prerequisites','trg_license_certificate_notification',
                         'trg_license_varied_notification')
  LOOP
    d := pg_get_functiondef(r.oid);
    n := regexp_replace(d,
           'public\.licensees WHERE license_id = ([A-Za-z_\.]+) LIMIT 1',
           'public.licensees WHERE id = public.entity_for_license(\1) LIMIT 1', 'g');
    IF n = d THEN
      IF d LIKE '%public.entity_for_license(%' THEN CONTINUE; END IF;
      RAISE EXCEPTION 'institution lookup not found in %', r.proname;
    END IF;
    EXECUTE n;
  END LOOP;
END
$mig$;

CREATE OR REPLACE FUNCTION public.licensee_ids_for_license(_license_id uuid)
 RETURNS SETOF uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT id FROM public.licensees WHERE license_id = _license_id
  UNION
  SELECT x.e FROM (SELECT public.entity_for_license(_license_id) AS e) x WHERE x.e IS NOT NULL
$function$;