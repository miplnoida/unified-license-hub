-- Rollback notes for 0163-0166 (Modules 06-07 run 6, 2026-12-21). Run only the part being undone.

-- 0163: re-apply the definition of public.license_lifecycle_step from
--   supabase/migrations/20260821162937_c45f4626-d504-4e7f-9711-e42665a428b8.sql
--   (the version without the "record legal basis from the payload" statement).
--   Effect of undoing: "Confirm lapse" and other legal-basis decisions become a dead end again (DEF-E3-125).

-- 0164 / 0166: put the first-licence lookup back in the routines they changed.
DO $rb$
DECLARE r record; d text; n text;
BEGIN
  FOR r IN SELECT p.oid FROM pg_proc p
            WHERE p.pronamespace = 'public'::regnamespace
              AND p.proname IN ('auto_seed_supervisory_plan_from_license','can_read_license',
                'license_apply_due_status_change','license_case','license_lifecycle_action',
                'license_matter_prerequisites','trg_license_certificate_notification',
                'trg_license_varied_notification','license_lifecycle_work_queue',
                'license_register_page','get_application_list_page')
  LOOP
    d := pg_get_functiondef(r.oid);
    n := regexp_replace(d, 'public\.licensees WHERE id = public\.entity_for_license\(([A-Za-z_\.]+)\) LIMIT 1',
                           'public.licensees WHERE license_id = \1 LIMIT 1', 'g');
    n := regexp_replace(n, 'LEFT JOIN public\.licensees ([a-z]+) ON \1\.id = public\.entity_for_license\(([a-z]+)\.id\)',
                           'LEFT JOIN public.licensees \1 ON \1.license_id = \2.id', 'g');
    IF n <> d THEN EXECUTE n; END IF;
  END LOOP;
END $rb$;
CREATE OR REPLACE FUNCTION public.licensee_ids_for_license(_license_id uuid)
 RETURNS SETOF uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $f$ SELECT id FROM public.licensees WHERE license_id = _license_id $f$;

-- 0165: institution users no longer read supervisory actions (the page is empty again).
DROP POLICY prudential_actions_read ON public.prudential_actions;
CREATE POLICY prudential_actions_read ON public.prudential_actions
  FOR SELECT TO authenticated
  USING (public.can_read_prudential_entity(auth.uid(), entity_id)
      OR public.can_read_examination_linked_action(auth.uid(), source_type, source_id));
-- (the original policy had no TO clause; keep TO authenticated - signed-out visitors never read this table)
-- is_prudential_action_entity_user: remove the entity_user_memberships branch to restore the earlier responder rule.
DROP FUNCTION IF EXISTS public.prudential_action_issued_to_caller(uuid, uuid);
