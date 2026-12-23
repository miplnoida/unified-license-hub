-- Module 17 (T17-01, T17-03): a registered document's file can be fetched only when its check has
-- released it, by someone who may see the document and holds the download right (or owns it).
CREATE OR REPLACE FUNCTION public.dms_record_download(_version_id uuid)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE v public.document_versions; g public.document_groups;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not_authenticated'; END IF;
  SELECT * INTO v FROM public.document_versions WHERE id = _version_id;
  IF v.id IS NULL THEN RAISE EXCEPTION 'document_not_found' USING ERRCODE = 'PT404'; END IF;
  g := public.dms_assert_can_manage(v.group_id, 'download');
  IF g.disposition_status = 'disposed' THEN RAISE EXCEPTION 'document_disposed'; END IF;
  IF COALESCE(v.is_deleted, false) THEN RAISE EXCEPTION 'document_not_found' USING ERRCODE = 'PT404'; END IF;
  IF NOT public.dms_version_scan_clean(_version_id) THEN RAISE EXCEPTION 'scan_not_clean'; END IF;
  PERFORM public.dms_log(v.group_id, v.id, 'downloaded', jsonb_build_object('version', v.version));
  RETURN jsonb_build_object('bucket', COALESCE(v.bucket, 'secure-documents'), 'storage_path', v.storage_path,
                            'file_name', v.original_file_name, 'mime_type', v.mime_type, 'version', v.version);
END $function$;
REVOKE ALL ON FUNCTION public.dms_record_download(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.dms_record_download(uuid) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.sec_secure_document_readable(_name text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE uid uuid := auth.uid(); top text; owner uuid; fu record; dv record;
BEGIN
  IF uid IS NULL OR _name IS NULL THEN RETURN false; END IF;
  IF public.dms_storage_path_disposed(_name) THEN RETURN false; END IF;  -- disposed: closed to everyone
  -- A registered document: released by its check, visible to the caller, and download right or owner.
  IF split_part(_name, '/', 2) = 'dms-ingest' THEN
    SELECT v.id, v.group_id, g.owner_id INTO dv
      FROM public.document_versions v JOIN public.document_groups g ON g.id = v.group_id
     WHERE v.storage_path = _name LIMIT 1;
    IF FOUND THEN
      RETURN public.dms_version_scan_clean(dv.id) AND public.dms_can_view_document(dv.group_id)
         AND (public.is_super_admin(uid) OR dv.owner_id = uid
              OR public.has_permission(uid, 'document_management', 'download'));
    END IF;
  END IF;
  top := split_part(_name, '/', 1);
  IF public.is_super_admin(uid) THEN RETURN true; END IF;
  IF top = uid::text THEN RETURN true; END IF;                 -- uploader
  IF public.is_internal_staff(uid) THEN                        -- staff by module authority
    IF public.has_permission(uid,'licensee_management','view_all_entities')
        OR public.has_permission(uid,'audit_management','view')
        OR public.has_permission(uid,'application_management','view')
        OR public.has_permission(uid,'complaint_management','view')
        OR public.has_permission(uid,'returns_management','view') THEN
      RETURN true;
    END IF;
    -- Institution's answer to an examination information request: readable by staff who may read that examination.
    IF split_part(_name, '/', 3) = 'examination_data_request'
       AND split_part(_name, '/', 4) ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
      RETURN EXISTS (
        SELECT 1 FROM public.examination_data_requests r
        JOIN public.examinations e ON e.id = r.examination_id
        WHERE r.id = split_part(_name, '/', 4)::uuid
          AND public.can_read_examination_in_domain(uid, e.entity_id, e.domain_code));
    END IF;
    RETURN false;
  END IF;
  IF top = 'registrations' THEN RETURN false; END IF;          -- registrants: separate owner policy
  -- External: metadata authority first.
  SELECT entity_type, entity_id INTO fu FROM public.file_uploads WHERE file_path = _name LIMIT 1;
  IF FOUND AND fu.entity_type = 'application' AND fu.entity_id ~ '^[0-9a-f-]{36}$' THEN
    RETURN public.external_can_access_application(uid, fu.entity_id::uuid, 'can_view');
  END IF;
  -- External: same organisation as the uploader (canonical entity membership).
  IF top !~ '^[0-9a-f-]{36}$' THEN RETURN false; END IF;
  owner := top::uuid;
  RETURN EXISTS (SELECT 1 FROM public.external_user_entity_ids(uid) a
                 JOIN public.external_user_entity_ids(owner) b ON a = b);
END $function$;
