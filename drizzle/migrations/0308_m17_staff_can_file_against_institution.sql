-- Module 17: an officer who may read an institution can file and link documents against it.
-- The earlier check used the institution-membership rule, which is never true for staff, so every
-- staff upload was left "needs filing" and staff could not link a document to an institution.
CREATE OR REPLACE FUNCTION public.dms_actor_covers_entity(_entity_id uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT _entity_id IS NOT NULL AND auth.uid() IS NOT NULL AND (
    public.can_current_user_access_licensee(_entity_id, NULL)
    OR (public.is_doc_staff(auth.uid()) AND public.can_read_licensee(auth.uid(), _entity_id)));
$function$;
REVOKE ALL ON FUNCTION public.dms_actor_covers_entity(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.dms_actor_covers_entity(uuid) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.dms_ingest_begin(_mode text, _picker_type text, _record_id uuid, _document_group_id uuid DEFAULT NULL::uuid, _category_code text DEFAULT NULL::text, _type_code text DEFAULT NULL::text, _evidentiary_role text DEFAULT NULL::text, _source_module text DEFAULT NULL::text)
 RETURNS TABLE(session_id uuid, bucket text, storage_prefix text, mode text, expires_at timestamp with time zone)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _actor uuid := auth.uid();
  _mode_u text := upper(btrim(COALESCE(_mode, 'NEW_DOCUMENT')));
  _resolved jsonb;
  _target text;
  _entity uuid;
  _group public.document_groups;
  _sid uuid;
  _prefix text;
BEGIN
  IF _actor IS NULL THEN RAISE EXCEPTION 'not_authenticated'; END IF;
  IF _mode_u NOT IN ('NEW_DOCUMENT','NEW_VERSION') THEN RAISE EXCEPTION 'invalid_mode'; END IF;
  IF NOT (public.is_super_admin(_actor) OR public.dms_has('upload')) THEN
    RAISE EXCEPTION 'forbidden_action_upload';
  END IF;

  -- Business context: the record must exist and be inside the caller's own scope.
  _resolved := public.record_picker_target_resolve(_picker_type, _record_id);
  IF NOT (_resolved->>'visible')::boolean THEN
    RAISE EXCEPTION 'target_not_found_or_out_of_scope';
  END IF;
  _target := _resolved->>'target_type';

  -- Owning entity is derived server-side, never supplied by an officer.
  IF (_resolved->>'picker_type') = 'entity' THEN
    _entity := _record_id;
  ELSE
    _entity := public.dms_resolve_source_entity(_target, _record_id::text);
  END IF;
  IF _entity IS NOT NULL AND NOT (public.is_super_admin(_actor) OR public.dms_has('bulk_manage')
                                  OR public.dms_actor_covers_entity(_entity)) THEN
    _entity := NULL;
  END IF;

  IF _category_code IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM public.document_categories WHERE code = _category_code AND is_active) THEN
    RAISE EXCEPTION 'invalid_document_category';
  END IF;
  IF _type_code IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM public.document_types WHERE code = _type_code AND is_active) THEN
    RAISE EXCEPTION 'invalid_document_type';
  END IF;

  IF _mode_u = 'NEW_VERSION' THEN
    IF _document_group_id IS NULL THEN RAISE EXCEPTION 'document_required_for_new_version'; END IF;
    -- Raises when the caller cannot see the document or lacks create_version.
    _group := public.dms_assert_can_manage(_document_group_id, 'create_version');
  ELSE
    _document_group_id := NULL;
  END IF;

  _sid := gen_random_uuid();
  _prefix := _actor::text || '/dms-ingest/' || _sid::text;

  INSERT INTO public.dms_ingest_sessions (
    id, actor_id, mode, document_group_id, entity_id, picker_type, canonical_target_type,
    source_module, source_record_id, source_reference, category_code, type_code,
    evidentiary_role, storage_prefix
  ) VALUES (
    _sid, _actor, _mode_u, _document_group_id, _entity,
    _resolved->>'picker_type', _target,
    COALESCE(NULLIF(btrim(COALESCE(_source_module,'')), ''), _target),
    _record_id::text, _resolved->>'reference', _category_code, _type_code,
    NULLIF(btrim(COALESCE(_evidentiary_role,'')), ''), _prefix
  );

  RETURN QUERY
    SELECT s.id, s.storage_bucket, s.storage_prefix, s.mode, s.expires_at
      FROM public.dms_ingest_sessions s WHERE s.id = _sid;
END; $function$;

CREATE OR REPLACE FUNCTION public.dms_link_record(_group_id uuid, _target_type text, _target_id text, _relationship_type text DEFAULT 'attached_to'::text, _target_reference text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE g public.document_groups; new_id uuid;
BEGIN
  -- Retired vocabulary must never enter document_relationships.
  IF lower(COALESCE(_target_type, '')) IN ('inspection', 'return') THEN
    RAISE EXCEPTION 'non_canonical_target_type';
  END IF;

  g := public.dms_assert_can_manage(_group_id, 'link_record');
  IF _target_type = 'entity' THEN
    IF NOT (public.is_super_admin(auth.uid())
            OR public.dms_actor_covers_entity(_target_id::uuid)
            OR public.dms_has('bulk_manage')) THEN
      RAISE EXCEPTION 'forbidden_target_scope';
    END IF;
    IF g.primary_entity_id IS NOT NULL AND g.primary_entity_id::text <> _target_id
       AND NOT (public.is_super_admin(auth.uid())
                OR (public.dms_actor_covers_entity(g.primary_entity_id)
                    AND public.dms_actor_covers_entity(_target_id::uuid))) THEN
      RAISE EXCEPTION 'cross_entity_link_forbidden';
    END IF;
  END IF;

  INSERT INTO public.document_relationships (document_group_id, relationship_type, target_type, target_id, target_reference, created_by)
  VALUES (_group_id, _relationship_type, _target_type, _target_id, _target_reference, auth.uid())
  ON CONFLICT (document_group_id, target_type, target_id, relationship_type) DO UPDATE
    SET target_reference = COALESCE(EXCLUDED.target_reference, public.document_relationships.target_reference)
  RETURNING id INTO new_id;

  PERFORM public.dms_log(_group_id, NULL, 'record_linked',
    jsonb_build_object('target_type', _target_type, 'target_id', _target_id, 'relationship', _relationship_type));
  RETURN new_id;
END; $function$;

