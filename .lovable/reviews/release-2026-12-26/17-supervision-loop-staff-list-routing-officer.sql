-- 1. Supervision loop: the page opens with the conduct view permission, but its records still asked for an
--    older role label, so the Conduct Supervisor saw an empty page. Same permission on both sides now; each
--    person still sees only institutions inside their own responsibilities.
CREATE OR REPLACE FUNCTION public.conduct_loop_view_allowed()
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT public.can_view_conduct_intelligence()
      OR (public.is_internal_staff(auth.uid()) AND public.has_permission(auth.uid(), 'market_conduct', 'view'))
$function$;
REVOKE ALL ON FUNCTION public.conduct_loop_view_allowed() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.conduct_loop_view_allowed() TO authenticated, service_role;

DO $do$
DECLARE f regprocedure; d text; n int := 0;
BEGIN
  FOR f IN SELECT p.oid::regprocedure FROM pg_proc p WHERE p.pronamespace = 'public'::regnamespace
            AND p.proname IN ('conduct_supervision_learning','conduct_supervision_log_view','conduct_supervision_loop_cases',
                              'conduct_supervision_loop_summary','conduct_supervision_timeline','conduct_supervision_unresolved_risks') LOOP
    d := pg_get_functiondef(f);
    IF position('public.can_view_conduct_intelligence()' IN d) = 0 THEN RAISE EXCEPTION 'unexpected definition: %', f; END IF;
    EXECUTE replace(d, 'public.can_view_conduct_intelligence()', 'public.conduct_loop_view_allowed()');
    n := n + 1;
  END LOOP;
  IF n <> 6 THEN RAISE EXCEPTION 'expected 6 functions, found %', n; END IF;
END $do$;

-- 2. Employee Management: a person who may view staff accounts lists those inside their own regulators, never a
--    privileged account. Until now only the older role labels opened the list.
CREATE OR REPLACE FUNCTION public.sec_visible_staff_ids(_actor uuid)
 RETURNS uuid[] LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
BEGIN
  IF _actor IS NULL OR NOT public.is_internal_staff(_actor) OR NOT public.has_permission(_actor, 'user_management', 'view') THEN
    RETURN '{}';
  END IF;
  RETURN (SELECT COALESCE(array_agg(p.id), '{}') FROM public.profiles p
           WHERE p.user_type = 'employee' AND p.licensee_id IS NULL AND p.id <> _actor
             AND NOT public.sec_user_is_privileged(p.id)
             AND public.sec_actor_covers_regulators(_actor, public.sec_user_regulators(p.id)));
END $function$;
REVOKE ALL ON FUNCTION public.sec_visible_staff_ids(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.sec_visible_staff_ids(uuid) TO authenticated, service_role;
DROP POLICY IF EXISTS "User managers read staff in their regulators" ON public.profiles;
CREATE POLICY "User managers read staff in their regulators" ON public.profiles FOR SELECT TO authenticated
  USING (id = ANY ((SELECT public.sec_visible_staff_ids((SELECT auth.uid())))::uuid[]));

-- 3. Routing rules name a real staff account, so the officer a rule chooses also receives the deadline notices.
ALTER TABLE public.correspondence_routing_rules ADD COLUMN IF NOT EXISTS assign_officer_id uuid;
COMMENT ON COLUMN public.correspondence_routing_rules.assign_officer_id IS 'Staff account the rule assigns; assign_officer keeps the name shown on screen.';
CREATE OR REPLACE FUNCTION public.correspondence_rule_officer(_officer uuid)
 RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$ SELECT p.id FROM public.profiles p WHERE p.id = _officer AND p.status = 'active' AND public.is_internal_staff(p.id) $function$;
REVOKE ALL ON FUNCTION public.correspondence_rule_officer(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.correspondence_rule_officer(uuid) TO service_role;
CREATE OR REPLACE FUNCTION public.correspondence_routing_rule_officer_guard()
 RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.assign_officer_id IS NULL THEN
    NEW.assign_officer := NULL;
  ELSIF TG_OP = 'INSERT' OR NEW.assign_officer_id IS DISTINCT FROM OLD.assign_officer_id THEN
    IF public.correspondence_rule_officer(NEW.assign_officer_id) IS NULL THEN
      RAISE EXCEPTION 'The selected officer is not an active staff account.' USING ERRCODE = '22023';
    END IF;
    SELECT COALESCE(full_name, email) INTO NEW.assign_officer FROM public.profiles WHERE id = NEW.assign_officer_id;
  END IF;
  RETURN NEW;
END $function$;
DROP TRIGGER IF EXISTS trg_correspondence_routing_rule_officer ON public.correspondence_routing_rules;
CREATE TRIGGER trg_correspondence_routing_rule_officer BEFORE INSERT OR UPDATE ON public.correspondence_routing_rules
  FOR EACH ROW EXECUTE FUNCTION public.correspondence_routing_rule_officer_guard();

DO $do$
DECLARE f regprocedure; d text; n int := 0;
BEGIN
  FOR f IN SELECT p.oid::regprocedure FROM pg_proc p WHERE p.pronamespace = 'public'::regnamespace AND p.proname = 'create_correspondence_thread' LOOP
    d := pg_get_functiondef(f);
    IF (length(d) - length(replace(d, 'assigned_unit, assigned_officer,', ''))) / length('assigned_unit, assigned_officer,') <> 1
       OR (length(d) - length(replace(d, 'v_rule.assign_unit, v_rule.assign_officer,', ''))) / length('v_rule.assign_unit, v_rule.assign_officer,') <> 1 THEN
      RAISE EXCEPTION 'unexpected definition: %', f;
    END IF;
    d := replace(d, 'assigned_unit, assigned_officer,', 'assigned_unit, assigned_officer, assigned_officer_id,');
    -- An officer who has since left is not assigned; the unit still receives the thread.
    d := replace(d, 'v_rule.assign_unit, v_rule.assign_officer,',
      'v_rule.assign_unit, CASE WHEN public.correspondence_rule_officer(v_rule.assign_officer_id) IS NOT NULL THEN v_rule.assign_officer END, public.correspondence_rule_officer(v_rule.assign_officer_id),');
    EXECUTE d;
    n := n + 1;
  END LOOP;
  IF n <> 2 THEN RAISE EXCEPTION 'expected 2 versions, found %', n; END IF;
END $do$;
