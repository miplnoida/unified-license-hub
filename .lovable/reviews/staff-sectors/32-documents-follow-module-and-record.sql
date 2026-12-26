-- A member of staff opens an uploaded document only with the right for the area it belongs to, and only when its record is
-- within reach (document_source_in_scope). Being in the same regulator is not enough. Audit access and the document
-- register's own view right stay, still limited to the person's regulators. AML/CFT documents keep today's rules.
CREATE FUNCTION public.document_staff_right(_user uuid, _type text, _id text) RETURNS boolean
 LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
DECLARE t text := lower(COALESCE(_type,''));
BEGIN
  IF _user IS NULL THEN RETURN false; END IF;
  IF NOT public.is_internal_staff(_user) OR public.is_super_admin(_user) OR t LIKE 'aml%' THEN RETURN true; END IF;
  IF public.has_permission(_user,'audit_management','view') OR public.has_permission(_user,'document_management','view') THEN RETURN true; END IF;
  RETURN CASE
    WHEN t IN ('application','applications','pre_application','post_application','pre_license_application','post_license_application','form_submission','rfi','application_rfi','rfi_response','application_rfi_response')
      THEN public.has_permission(_user,'application_management','view')
        OR (t IN ('post_application','post_license_application') AND public.has_permission(_user,'license_management','view'))
        OR (public.safe_uuid(_id) IS NOT NULL AND public.can_read_application(_user, public.safe_uuid(_id)))
    WHEN t = 'registration' THEN public.has_permission(_user,'registration_management','view')
    WHEN t IN ('payment','payments') THEN public.has_permission(_user,'application_management','view') OR public.payment_finance_can_read(_user, public.safe_uuid(_id))
    WHEN t LIKE 'return%' OR t = 'compliance_return' THEN public.has_permission(_user,'returns_management','view') OR (t = 'compliance_return' AND public.has_permission(_user,'compliance_management','view'))
    WHEN t LIKE 'examination%' OR t = 'inspection' THEN public.has_permission(_user,'inspection_management','view') OR public.has_permission(_user,'prudential_supervision','view')
    WHEN t LIKE 'prudential%' THEN public.has_permission(_user,'prudential_supervision','view')
    WHEN t LIKE 'complaint%' THEN public.has_permission(_user,'complaint_management','view')
    WHEN t LIKE 'conduct%' THEN public.has_permission(_user,'market_conduct','view') OR public.has_permission(_user,'market_conduct_investigation','view')
    WHEN t LIKE 'supervisory%' OR t LIKE 'thematic%' THEN public.has_permission(_user,'supervisory_spine','view') OR public.has_permission(_user,'prudential_supervision','view')
        OR public.has_permission(_user,'inspection_management','view') OR public.has_permission(_user,'market_conduct','view')
    WHEN t LIKE 'enforcement%' THEN public.has_permission(_user,'enforcement_management','view')
    WHEN t LIKE 'fp\_%' OR t LIKE 'fit_and_proper%' THEN public.has_permission(_user,'fit_and_proper','view')
    WHEN t LIKE 'correspondence%' THEN public.has_permission(_user,'correspondence_management','view')
    WHEN t IN ('license','licenses','licence') OR t LIKE 'license\_%' THEN public.has_permission(_user,'license_management','view')
    WHEN t IN ('licensee','licensees','entity','institution') THEN public.has_permission(_user,'licensee_management','view') OR public.has_permission(_user,'document_management','view_entity')
    ELSE false END;
END $f$;

CREATE FUNCTION public.document_open_to(_user uuid, _type text, _id text) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT public.document_staff_right(_user,_type,_id) AND public.document_source_in_scope(_user,_type,_id) $f$;

-- A stored file: every record it is filed on must be open to the person. A file with no record is read from its path
-- (owner/form-management/kind/record/...); when neither names a record, only the uploader, audit and the register open it.
CREATE FUNCTION public.document_file_open_to(_user uuid, _name text) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 WITH refs AS (
   SELECT f.entity_type::text t, f.entity_id::text i, f.uploaded_by o FROM public.file_uploads f WHERE f.file_path = _name
   UNION ALL SELECT d.entity_type::text, d.entity_id::text, d.uploaded_by FROM public.documents d WHERE d.file_path = _name
 )
 SELECT CASE WHEN EXISTS (SELECT 1 FROM refs) THEN NOT EXISTS (SELECT 1 FROM refs WHERE o IS DISTINCT FROM _user AND NOT public.document_open_to(_user, t, i))
   WHEN split_part(_name,'/',2) = 'form-management' THEN public.document_open_to(_user, split_part(_name,'/',3), split_part(_name,'/',4))
   WHEN split_part(_name,'/',1) IN ('applications','registrations') THEN public.document_open_to(_user, rtrim(split_part(_name,'/',1),'s'), split_part(_name,'/',2))
   WHEN split_part(_name,'/',2) ~ '^[a-z_]+$' THEN public.document_open_to(_user, split_part(_name,'/',2), split_part(_name,'/',3))
   ELSE public.document_open_to(_user, NULL, NULL) END $f$;
REVOKE ALL ON FUNCTION public.document_staff_right(uuid,text,text), public.document_open_to(uuid,text,text), public.document_file_open_to(uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.document_staff_right(uuid,text,text), public.document_open_to(uuid,text,text), public.document_file_open_to(uuid,text) TO authenticated, service_role;


CREATE OR REPLACE FUNCTION public.sec_secure_document_readable(_name text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE uid uuid := auth.uid(); top text; owner uuid; fu record; dv record; fs record;
BEGIN
  IF uid IS NULL OR _name IS NULL THEN RETURN false; END IF;
  IF public.dms_storage_path_disposed(_name) THEN RETURN false; END IF;  -- disposed: closed to everyone
  -- File check: a held-back file is closed to everyone; a file still waiting for its check (or whose
  -- check failed) can be read only by the person who uploaded it.
  SELECT f.scan_status, f.is_quarantined, f.uploaded_by INTO fs
    FROM public.file_uploads f WHERE f.file_path = _name ORDER BY f.created_at DESC LIMIT 1;
  IF FOUND THEN
    IF fs.is_quarantined OR fs.scan_status IN ('suspicious','infected','quarantined') THEN RETURN false; END IF;
    IF fs.scan_status NOT IN ('clean','legacy_unverified') AND fs.uploaded_by IS DISTINCT FROM uid THEN RETURN false; END IF;
  END IF;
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
  IF NOT public.application_file_within_responsibility(uid,_name) OR NOT public.institution_file_within_scope(uid,_name) THEN RETURN false; END IF;
  IF public.is_internal_staff(uid) THEN                        -- staff by module authority
    RETURN public.document_file_open_to(uid, _name);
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

CREATE OR REPLACE FUNCTION public.user_can_access_document_object(_object_name text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  rec record;
BEGIN
  IF uid IS NULL THEN
    RETURN false;
  END IF;

  IF public.is_internal_staff(uid) THEN
    RETURN public.is_super_admin(uid)
        OR (public.application_file_within_responsibility(uid,_object_name) AND public.document_file_open_to(uid,_object_name));
  END IF;

  SELECT uploaded_by, entity_type, entity_id::text AS entity_id
    INTO rec
    FROM public.documents
   WHERE file_path = _object_name
   LIMIT 1;

  IF NOT FOUND THEN
    SELECT uploaded_by, entity_type, entity_id::text AS entity_id
      INTO rec
      FROM public.file_uploads
     WHERE file_path = _object_name
     LIMIT 1;
  END IF;

  IF NOT FOUND THEN
    RETURN false;
  END IF;

  IF rec.uploaded_by = uid THEN
    RETURN true;
  END IF;

  IF rec.entity_type = 'application' AND rec.entity_id IS NOT NULL THEN
    RETURN EXISTS (
      SELECT 1 FROM public.applications
      WHERE id::text = rec.entity_id AND applicant_id = uid
    );
  END IF;

  RETURN false;
END;
$function$;

CREATE OR REPLACE FUNCTION public.dms_can_view_document(_group_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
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
               AND public.document_staff_right(auth.uid(), COALESCE(NULLIF(g.entity_type,''), CASE WHEN g.primary_entity_id IS NOT NULL THEN 'institution' END), g.entity_id::text)
               AND (COALESCE(g.confidentiality_classification,'entity') IN ('public','entity')
                    OR (g.confidentiality_classification = 'regulator_internal' AND public.dms_has('view_internal'))
                    OR (g.confidentiality_classification IN ('restricted','confidential','legal_privileged')
                        AND public.dms_has('view_restricted')))
               -- Institution scope: inside the officer's institutions, or (no institution yet / whole
               -- register) only with the document right meant for that.
               AND ((g.primary_entity_id IS NOT NULL AND public.can_read_licensee(auth.uid(), g.primary_entity_id)
                     AND (lower(COALESCE(g.source_module,'')) LIKE 'aml%' OR public.institution_in_scope(auth.uid(), g.primary_entity_id, 'case')))
                    OR (g.primary_entity_id IS NULL AND public.dms_has('view'))
                    OR public.dms_has('bulk_manage')))
           OR (g.primary_entity_id IS NOT NULL
               AND NOT public.is_doc_staff(auth.uid())
               AND COALESCE(g.confidentiality_classification,'entity') IN ('public','entity')
               AND public.can_current_user_access_licensee(g.primary_entity_id, NULL))
       END);
$function$;

CREATE OR REPLACE FUNCTION public.dms_staff_reads_source(_user uuid, _entity_type text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF _user IS NULL OR NOT public.is_internal_staff(_user) THEN RETURN false; END IF;
  RETURN CASE
    WHEN _entity_type IN ('application','form_submission')
      THEN public.has_permission(_user,'application_management','view')
    WHEN _entity_type = 'registration'
      THEN public.has_permission(_user,'registration_management','view')
    WHEN _entity_type = 'post_license_application'
      THEN public.has_permission(_user,'application_management','view') OR public.has_permission(_user,'license_management','view')
    WHEN _entity_type IN ('return_filing_requirement','return_filing','return')
      THEN public.has_permission(_user,'returns_management','view')
    WHEN _entity_type LIKE 'prudential%'
      THEN public.has_permission(_user,'prudential_supervision','view')
    WHEN _entity_type LIKE 'complaint%'
      THEN public.has_permission(_user,'complaint_management','view')
    WHEN _entity_type LIKE 'examination%' OR _entity_type = 'inspection'
      THEN public.has_permission(_user,'inspection_management','view') OR public.has_permission(_user,'prudential_supervision','view')
    WHEN _entity_type LIKE 'fp_%' OR _entity_type LIKE 'fit_and_proper%'
      THEN public.has_permission(_user,'fit_and_proper','view')
    WHEN _entity_type LIKE 'enforcement%'
      THEN public.has_permission(_user,'enforcement_management','view')
    ELSE false END;
END $function$;

ALTER POLICY document_follows_record ON public.file_uploads USING ((uploaded_by = (SELECT auth.uid())) OR public.document_open_to((SELECT auth.uid()), entity_type, entity_id));

ALTER POLICY document_follows_record ON public.document_groups USING ((owner_id = (SELECT auth.uid())) OR public.document_open_to((SELECT auth.uid()), COALESCE(NULLIF(entity_type,''), CASE WHEN primary_entity_id IS NOT NULL THEN 'institution' END), COALESCE(entity_id::text, primary_entity_id::text)));

ALTER POLICY document_follows_record ON public.documents USING ((uploaded_by = (SELECT auth.uid())) OR public.document_open_to((SELECT auth.uid()), entity_type, entity_id::text));