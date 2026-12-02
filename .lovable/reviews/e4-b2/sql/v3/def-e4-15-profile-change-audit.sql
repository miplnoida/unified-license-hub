-- DEF-E4-15 - profile changes are written to the activity log. NOT APPLIED.
-- Today an edit of a profile (own details or by an administrator) leaves no activity-log entry.
-- One entry per change: who changed it, whose profile, which fields, old and new values, when.
-- The profile holds no password or secret, so none can be logged; the search index and
-- timestamp columns are ignored. A change with no real difference writes nothing.
-- The entry is written in the same transaction as the change: if it cannot be written, the
-- change is refused (no unlogged profile change). Existing rows and history are not touched.
CREATE OR REPLACE FUNCTION public.trg_profiles_audit_changes()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE
  v_old jsonb := to_jsonb(OLD) - ARRAY['search_vector', 'updated_at', 'created_at'];
  v_new jsonb := to_jsonb(NEW) - ARRAY['search_vector', 'updated_at', 'created_at'];
  v_fields text[];
  v_actor uuid := auth.uid();
BEGIN
  SELECT array_agg(n.key ORDER BY n.key) INTO v_fields
    FROM jsonb_each(v_new) n
   WHERE n.value IS DISTINCT FROM v_old -> n.key;
  IF v_fields IS NULL THEN RETURN NULL; END IF;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value, metadata)
  VALUES (v_actor, 'profile_updated', 'profile', NEW.id::text,
          (SELECT jsonb_object_agg(k, v_old -> k) FROM unnest(v_fields) AS k),
          (SELECT jsonb_object_agg(k, v_new -> k) FROM unnest(v_fields) AS k),
          jsonb_build_object('changed_fields', to_jsonb(v_fields),
                             'self_service', v_actor IS NOT NULL AND v_actor = NEW.id,
                             'actor_kind', CASE WHEN v_actor IS NULL THEN 'system' ELSE 'user' END));
  RETURN NULL;
END;
$fn$;
REVOKE ALL ON FUNCTION public.trg_profiles_audit_changes() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_profiles_audit_changes ON public.profiles;
CREATE TRIGGER trg_profiles_audit_changes
  AFTER UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.trg_profiles_audit_changes();
