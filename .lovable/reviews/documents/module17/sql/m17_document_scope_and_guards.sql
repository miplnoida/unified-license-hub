-- Module 17 (DEF-E3-52 and new findings): the Document Register shows staff only documents of
-- institutions inside their scope; holds, retention, disposal state and stored version details
-- can no longer be changed by writing to the tables directly; disposed documents are closed.

-- Staff who may read document records at all: the same module rights the file store accepts.
CREATE OR REPLACE FUNCTION public.dms_staff_module_reader(_user uuid)
 RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
BEGIN
  IF _user IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;
  IF NOT public.is_internal_staff(_user) THEN RETURN false; END IF;
  RETURN public.has_permission(_user,'document_management','view')
      OR public.has_permission(_user,'licensee_management','view_all_entities')
      OR public.has_permission(_user,'licensee_management','view')
      OR public.has_permission(_user,'audit_management','view')
      OR public.has_permission(_user,'application_management','view')
      OR public.has_permission(_user,'complaint_management','view')
      OR public.has_permission(_user,'returns_management','view')
      OR public.has_permission(_user,'inspection_management','view')
      OR public.has_permission(_user,'prudential_supervision','view')
      OR public.has_permission(_user,'fit_and_proper','view')
      OR public.has_permission(_user,'enforcement_management','view')
      OR public.has_permission(_user,'market_conduct','view')
      OR public.has_permission(_user,'license_management','view')
      OR public.has_permission(_user,'registration_management','view');
END $function$;
REVOKE ALL ON FUNCTION public.dms_staff_module_reader(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.dms_staff_module_reader(uuid) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.dms_can_view_document(_group_id uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.document_groups g
     WHERE g.id = _group_id
       AND auth.uid() IS NOT NULL
       AND CASE
         -- A disposed document is closed to everyone; only records staff see that it existed.
         WHEN g.disposition_status = 'disposed'
           THEN public.is_super_admin(auth.uid()) OR public.dms_has('manage_retention')
         ELSE
           public.is_super_admin(auth.uid())
           OR g.owner_id = auth.uid()
           OR (public.is_doc_staff(auth.uid())
               AND (COALESCE(g.confidentiality_classification,'entity') IN ('public','entity')
                    OR (g.confidentiality_classification = 'regulator_internal' AND public.dms_has('view_internal'))
                    OR (g.confidentiality_classification IN ('restricted','confidential','legal_privileged')
                        AND public.dms_has('view_restricted')))
               -- Institution scope: inside the officer's institutions, or (no institution yet / whole
               -- register) only with the document right meant for that.
               AND ((g.primary_entity_id IS NOT NULL AND public.can_current_user_access_licensee(g.primary_entity_id, NULL))
                    OR (g.primary_entity_id IS NULL AND public.dms_has('view'))
                    OR public.dms_has('bulk_manage')))
           OR (g.primary_entity_id IS NOT NULL
               AND NOT public.is_doc_staff(auth.uid())
               AND COALESCE(g.confidentiality_classification,'entity') IN ('public','entity')
               AND public.can_current_user_access_licensee(g.primary_entity_id, NULL))
       END);
$function$;

-- Direct reads of the document tables.
DROP POLICY IF EXISTS doc_groups_select_own_or_staff ON public.document_groups;
CREATE POLICY doc_groups_select_own_or_staff ON public.document_groups FOR SELECT TO authenticated
  USING (
    CASE WHEN disposition_status = 'disposed'
      THEN public.is_super_admin(auth.uid()) OR public.dms_has('manage_retention')
      ELSE owner_id = auth.uid()
        OR (SELECT public.dms_staff_module_reader(auth.uid()))
        OR (public.is_doc_staff(auth.uid()) AND primary_entity_id IS NOT NULL
            AND public.can_current_user_access_licensee(primary_entity_id, NULL))
    END);

DROP POLICY IF EXISTS doc_groups_delete_own_or_staff ON public.document_groups;
CREATE POLICY doc_groups_delete_own_or_staff ON public.document_groups FOR DELETE TO authenticated
  USING (owner_id = auth.uid() OR public.is_super_admin(auth.uid()));

-- Legal holds: read with the document; written only by the hold commands.
DROP POLICY IF EXISTS document_holds_staff_write ON public.document_holds;
DROP POLICY IF EXISTS document_holds_staff_read ON public.document_holds;
CREATE POLICY document_holds_read_with_document ON public.document_holds FOR SELECT TO authenticated
  USING (public.dms_can_view_document(document_group_id));
REVOKE ALL ON public.document_holds FROM anon;
REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON public.document_holds FROM authenticated;

-- Governed fields of a document change only through the document commands.
CREATE OR REPLACE FUNCTION public.tg_document_groups_governed_guard()
 RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public'
AS $function$
BEGIN
  IF current_user IN ('service_role','postgres','supabase_admin','app_certification_runner','sandbox_exec') THEN
    RETURN COALESCE(NEW, OLD);
  END IF;
  IF TG_OP = 'DELETE' THEN
    IF OLD.legal_hold_status = 'on_hold' THEN RAISE EXCEPTION 'document_on_legal_hold' USING ERRCODE = '42501'; END IF;
    IF OLD.disposition_status = 'disposed' THEN RAISE EXCEPTION 'document_disposed' USING ERRCODE = '42501'; END IF;
    IF OLD.acceptance_status IN ('accepted','conditionally_accepted') THEN
      RAISE EXCEPTION 'accepted_evidence_cannot_be_deleted' USING ERRCODE = '42501';
    END IF;
    RETURN OLD;
  END IF;
  IF NEW.legal_hold_status IS DISTINCT FROM OLD.legal_hold_status
     OR NEW.retention_policy_id IS DISTINCT FROM OLD.retention_policy_id
     OR NEW.retention_start_date IS DISTINCT FROM OLD.retention_start_date
     OR NEW.retention_until IS DISTINCT FROM OLD.retention_until
     OR NEW.disposition_status IS DISTINCT FROM OLD.disposition_status
     OR NEW.document_reference IS DISTINCT FROM OLD.document_reference THEN
    RAISE EXCEPTION 'document_governed_field: holds, retention, disposal and the reference change only through the document commands'
      USING ERRCODE = '42501';
  END IF;
  IF OLD.legal_hold_status = 'on_hold' AND COALESCE(NEW.is_deleted,false) AND NOT COALESCE(OLD.is_deleted,false) THEN
    RAISE EXCEPTION 'document_on_legal_hold' USING ERRCODE = '42501';
  END IF;
  IF OLD.disposition_status = 'disposed' THEN RAISE EXCEPTION 'document_disposed' USING ERRCODE = '42501'; END IF;
  RETURN NEW;
END $function$;
DROP TRIGGER IF EXISTS trg_document_groups_governed_guard ON public.document_groups;
CREATE TRIGGER trg_document_groups_governed_guard BEFORE UPDATE OR DELETE ON public.document_groups
  FOR EACH ROW EXECUTE FUNCTION public.tg_document_groups_governed_guard();

-- A stored version (file, fingerprint, number) is never rewritten; under a hold it cannot be removed.
CREATE OR REPLACE FUNCTION public.tg_document_versions_immutable_guard()
 RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public'
AS $function$
DECLARE _hold text;
BEGIN
  IF current_user IN ('service_role','postgres','supabase_admin','app_certification_runner','sandbox_exec') THEN
    RETURN COALESCE(NEW, OLD);
  END IF;
  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION 'document_version_immutable: a stored version is never deleted' USING ERRCODE = '42501';
  END IF;
  IF NEW.checksum IS DISTINCT FROM OLD.checksum OR NEW.storage_path IS DISTINCT FROM OLD.storage_path
     OR NEW.bucket IS DISTINCT FROM OLD.bucket OR NEW.file_upload_id IS DISTINCT FROM OLD.file_upload_id
     OR NEW.version IS DISTINCT FROM OLD.version OR NEW.group_id IS DISTINCT FROM OLD.group_id
     OR NEW.file_size IS DISTINCT FROM OLD.file_size OR NEW.mime_type IS DISTINCT FROM OLD.mime_type
     OR NEW.original_file_name IS DISTINCT FROM OLD.original_file_name
     OR NEW.uploaded_by IS DISTINCT FROM OLD.uploaded_by OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
    RAISE EXCEPTION 'document_version_immutable: the file, fingerprint and number of a stored version cannot be changed'
      USING ERRCODE = '42501';
  END IF;
  IF (COALESCE(NEW.is_deleted,false) AND NOT COALESCE(OLD.is_deleted,false))
     OR (NEW.version_status IN ('deleted','withdrawn') AND NEW.version_status IS DISTINCT FROM OLD.version_status) THEN
    SELECT legal_hold_status INTO _hold FROM public.document_groups WHERE id = OLD.group_id;
    IF _hold = 'on_hold' THEN RAISE EXCEPTION 'document_on_legal_hold' USING ERRCODE = '42501'; END IF;
  END IF;
  RETURN NEW;
END $function$;
DROP TRIGGER IF EXISTS trg_document_versions_immutable_guard ON public.document_versions;
CREATE TRIGGER trg_document_versions_immutable_guard BEFORE UPDATE OR DELETE ON public.document_versions
  FOR EACH ROW EXECUTE FUNCTION public.tg_document_versions_immutable_guard();

CREATE INDEX IF NOT EXISTS idx_document_versions_storage_path ON public.document_versions (storage_path);
