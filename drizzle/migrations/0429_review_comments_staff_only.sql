-- Internal review comments are read only by the staff who hold the review permission
-- for the record's current workflow step.
--
-- The read rule pointed at the general "can this person see this record" test, which
-- also answers yes for the person who filed the record. A complainant could therefore
-- read the officers' internal comments on their own complaint. The comments now have
-- their own test that leaves that branch out.

SET search_path = '';

CREATE OR REPLACE FUNCTION public.can_read_review_comments(_user_id uuid, _entity_type text, _entity_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _step uuid;
  _ok boolean;
BEGIN
  IF _user_id IS NULL OR _entity_id IS NULL THEN
    RETURN false;
  END IF;

  IF EXISTS (SELECT 1 FROM public.profiles ps WHERE ps.id = _user_id AND ps.status = 'inactive') THEN
    RETURN false;
  END IF;

  IF public.is_collab_admin(_user_id) THEN
    RETURN true;
  END IF;

  -- The person who filed the record is not an officer: internal review comments stay
  -- with the staff who hold the review permission for the record's current step.
  SELECT ctx.step_id INTO _step
    FROM public.current_workflow_step_for(_entity_type, _entity_id) ctx
   LIMIT 1;

  IF _step IS NULL THEN
    RETURN false;
  END IF;

  SELECT true INTO _ok
    FROM public.review_step_permissions rsp
    JOIN public.user_dynamic_roles udr ON udr.role_id = rsp.role_id
   WHERE rsp.step_id = _step
     AND udr.user_id = _user_id
     AND rsp.enabled = true
     AND rsp.can_view = true
   LIMIT 1;

  RETURN COALESCE(_ok, false);
END;
$function$;

REVOKE EXECUTE ON FUNCTION public.can_read_review_comments(uuid, text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.can_read_review_comments(uuid, text, uuid) TO authenticated, service_role;

DROP POLICY IF EXISTS review_comments_select ON public.review_comments;

CREATE POLICY review_comments_select ON public.review_comments
  FOR SELECT TO authenticated
  USING (public.can_read_review_comments((SELECT auth.uid()), entity_type, entity_id));
