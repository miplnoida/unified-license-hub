exec(open('/tmp/ss/m/gen31.py').read().split('V="public')[0])
out.append("""-- A member of staff opens an uploaded document only with the right for the area it belongs to, and only when its record is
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
    WHEN t LIKE 'fp\\_%' OR t LIKE 'fit_and_proper%' THEN public.has_permission(_user,'fit_and_proper','view')
    WHEN t LIKE 'correspondence%' THEN public.has_permission(_user,'correspondence_management','view')
    WHEN t IN ('license','licenses','licence') OR t LIKE 'license\\_%' THEN public.has_permission(_user,'license_management','view')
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
""")
d=fdef("sec_secure_document_readable")[0]; before.append(d+";")
a=d.index("    -- Seeing every institution never opens"); b=d.index("    -- Institution's answer to an examination"); c=d.index("    RETURN false;\n  END IF;\n  IF top = 'registrations'")
x=d[:a]+"    RETURN public.document_file_open_to(uid, _name);\n  END IF;\n"+d[c+len("    RETURN false;\n  END IF;\n"):]
out.append(x+";")
patch("user_can_access_document_object",("RETURN public.application_file_within_responsibility(uid,_object_name);","RETURN public.is_super_admin(uid)\n        OR (public.application_file_within_responsibility(uid,_object_name) AND public.document_file_open_to(uid,_object_name));",1))
patch("dms_can_view_document",("           OR (public.is_doc_staff(auth.uid())\n","           OR (public.is_doc_staff(auth.uid())\n               AND public.document_staff_right(auth.uid(), COALESCE(NULLIF(g.entity_type,''), CASE WHEN g.primary_entity_id IS NOT NULL THEN 'institution' END), g.entity_id::text)\n",1))
patch("dms_staff_reads_source",("WHEN _entity_type IN ('application','form_submission','registration')\n      THEN public.has_permission(_user,'application_management','view')","WHEN _entity_type IN ('application','form_submission')\n      THEN public.has_permission(_user,'application_management','view')\n    WHEN _entity_type = 'registration'\n      THEN public.has_permission(_user,'registration_management','view')",1))
for t,o,i in (("file_uploads","uploaded_by","entity_id"),("document_groups","owner_id","entity_id"),("documents","uploaded_by","entity_id::text")):
    ty="entity_type"
    if t=="document_groups": ty="COALESCE(NULLIF(entity_type,''), CASE WHEN primary_entity_id IS NOT NULL THEN 'institution' END)"; i="COALESCE(entity_id::text, primary_entity_id::text)"
    out.append(f"ALTER POLICY document_follows_record ON public.{t} USING (({o} = (SELECT auth.uid())) OR public.document_open_to((SELECT auth.uid()), {ty}, {i}));")
    before.append(f"ALTER POLICY document_follows_record ON public.{t} USING (({o} = (SELECT auth.uid())) OR public.document_source_in_scope((SELECT auth.uid()), entity_type, {'entity_id::text'}));")
D="/dev-server/.lovable/reviews/staff-sectors/"
open(D+"32-before.sql","w").write("\n\n".join(before)); open(D+"32-documents-follow-module-and-record.sql","w").write("\n\n".join(out)); print(x[-2200:])
