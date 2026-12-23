-- Module 17 (T17-04): retention dates, legal hold and approved disposal as governed commands.
-- Owner decision 2026-12-23: approved disposal closes the document but keeps the file; it can be restored.

-- Retention dates follow the policy and the document's dates.
CREATE OR REPLACE FUNCTION public.tg_document_groups_retention_dates()
 RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public'
AS $function$
DECLARE pol public.document_retention_policies; _start date;
BEGIN
  IF TG_OP = 'UPDATE'
     AND NEW.retention_policy_id IS NOT DISTINCT FROM OLD.retention_policy_id
     AND NEW.document_date IS NOT DISTINCT FROM OLD.document_date
     AND NEW.reporting_period_end IS NOT DISTINCT FROM OLD.reporting_period_end THEN
    RETURN NEW;
  END IF;
  IF NEW.disposition_status = 'disposed' THEN RETURN NEW; END IF;
  IF NEW.retention_policy_id IS NULL THEN
    NEW.retention_start_date := NULL; NEW.retention_until := NULL;
    RETURN NEW;
  END IF;
  SELECT * INTO pol FROM public.document_retention_policies WHERE id = NEW.retention_policy_id;
  _start := CASE pol.retention_trigger
              WHEN 'document_date' THEN COALESCE(NEW.document_date, NEW.created_at::date, CURRENT_DATE)
              WHEN 'reporting_period_end' THEN COALESCE(NEW.reporting_period_end, NEW.document_date, NEW.created_at::date, CURRENT_DATE)
              ELSE COALESCE(NEW.created_at::date, CURRENT_DATE) END;
  NEW.retention_start_date := _start;
  NEW.retention_until := CASE WHEN pol.retention_years IS NULL THEN NULL
                              ELSE (_start + make_interval(years => pol.retention_years))::date END;
  RETURN NEW;
END $function$;
DROP TRIGGER IF EXISTS trg_document_groups_retention_dates ON public.document_groups;
CREATE TRIGGER trg_document_groups_retention_dates BEFORE INSERT OR UPDATE ON public.document_groups
  FOR EACH ROW EXECUTE FUNCTION public.tg_document_groups_retention_dates();

-- Existing documents: fill the dates their policy already implies.
UPDATE public.document_groups g
   SET retention_start_date = x.start_date,
       retention_until = CASE WHEN x.retention_years IS NULL THEN NULL
                              ELSE (x.start_date + make_interval(years => x.retention_years))::date END
  FROM (SELECT d.id, p.retention_years,
               CASE p.retention_trigger
                 WHEN 'document_date' THEN COALESCE(d.document_date, d.created_at::date)
                 WHEN 'reporting_period_end' THEN COALESCE(d.reporting_period_end, d.document_date, d.created_at::date)
                 ELSE d.created_at::date END AS start_date
          FROM public.document_groups d
          JOIN public.document_retention_policies p ON p.id = d.retention_policy_id
         WHERE d.retention_start_date IS NULL) x
 WHERE x.id = g.id;

-- Classification no longer changes retention without the retention right.
CREATE OR REPLACE FUNCTION public.dms_classify(_group_id uuid, _category_code text DEFAULT NULL::text, _type_code text DEFAULT NULL::text, _confidentiality text DEFAULT NULL::text, _publication_eligibility text DEFAULT NULL::text, _retention_policy_code text DEFAULT NULL::text)
 RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE
  g public.document_groups; cat uuid; typ uuid; ret uuid; ov jsonb := '{}'::jsonb;
BEGIN
  g := public.dms_assert_can_manage(_group_id, 'classify');
  IF g.disposition_status = 'disposed' THEN RAISE EXCEPTION 'document_disposed'; END IF;
  SELECT id INTO cat FROM public.document_categories WHERE code = _category_code AND is_active;
  SELECT id INTO typ FROM public.document_types WHERE code = _type_code AND is_active;
  SELECT id INTO ret FROM public.document_retention_policies WHERE code = _retention_policy_code AND is_active;
  IF _category_code IS NOT NULL AND cat IS NULL THEN RAISE EXCEPTION 'invalid_document_category'; END IF;
  IF _type_code IS NOT NULL AND typ IS NULL THEN RAISE EXCEPTION 'invalid_document_type'; END IF;
  IF _retention_policy_code IS NOT NULL AND ret IS NULL THEN RAISE EXCEPTION 'invalid_retention_policy'; END IF;
  IF ret IS NOT NULL AND ret IS DISTINCT FROM g.retention_policy_id THEN
    IF NOT (public.is_super_admin(auth.uid()) OR public.dms_has('manage_retention')) THEN
      RAISE EXCEPTION 'forbidden_action_manage_retention';
    END IF;
    IF g.legal_hold_status = 'on_hold' THEN RAISE EXCEPTION 'document_on_legal_hold'; END IF;
    ov := ov || jsonb_build_object('retention_policy_id', true);
  ELSE
    ret := NULL;
  END IF;

  IF _confidentiality IS NOT NULL THEN ov := ov || jsonb_build_object('confidentiality_classification', true); END IF;
  IF _publication_eligibility IS NOT NULL THEN ov := ov || jsonb_build_object('publication_eligibility', true); END IF;

  UPDATE public.document_groups SET
    category_id = COALESCE(cat, category_id),
    document_type_id = COALESCE(typ, document_type_id),
    confidentiality_classification = COALESCE(_confidentiality, confidentiality_classification),
    publication_eligibility = COALESCE(_publication_eligibility, publication_eligibility),
    retention_policy_id = COALESCE(ret, retention_policy_id),
    classification_overrides = COALESCE(classification_overrides,'{}'::jsonb) || ov,
    updated_at = now(), updated_by = auth.uid()
  WHERE id = _group_id;

  PERFORM public.dms_log(_group_id, NULL, 'classified',
    jsonb_build_object('category', _category_code, 'type', _type_code,
                       'confidentiality', _confidentiality, 'publication_eligibility', _publication_eligibility,
                       'retention_policy', CASE WHEN ret IS NOT NULL THEN _retention_policy_code END));
  RETURN _group_id;
END; $function$;

-- Legal hold
CREATE OR REPLACE FUNCTION public.dms_place_hold(_group_id uuid, _reason text, _reference text DEFAULT NULL)
 RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE g public.document_groups; _id uuid;
BEGIN
  g := public.dms_assert_can_manage(_group_id, 'manage_hold');
  IF g.disposition_status = 'disposed' THEN RAISE EXCEPTION 'document_disposed'; END IF;
  IF length(btrim(COALESCE(_reason,''))) < 10 THEN RAISE EXCEPTION 'hold_reason_required'; END IF;
  INSERT INTO public.document_holds (document_group_id, reason, reference, status, placed_by, placed_at)
  VALUES (_group_id, btrim(_reason), NULLIF(btrim(COALESCE(_reference,'')),''), 'active', auth.uid(), now())
  RETURNING id INTO _id;
  -- A disposal waiting for approval cannot go ahead while evidence is preserved.
  UPDATE public.document_disposal_requests
     SET status = 'cancelled', decided_at = now(), decision_note = 'Cancelled: a legal hold was placed on the document.'
   WHERE document_group_id = _group_id AND status = 'pending';
  UPDATE public.document_groups SET disposition_status = 'active'
   WHERE id = _group_id AND disposition_status = 'pending_disposal';
  PERFORM public.dms_log(_group_id, NULL, 'hold_placed',
    jsonb_build_object('hold_id', _id, 'reason', btrim(_reason), 'reference', _reference));
  RETURN _id;
END $function$;

CREATE OR REPLACE FUNCTION public.dms_release_hold(_hold_id uuid, _reason text)
 RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE h public.document_holds; g public.document_groups;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not_authenticated'; END IF;
  SELECT * INTO h FROM public.document_holds WHERE id = _hold_id FOR UPDATE;
  IF h.id IS NULL THEN RAISE EXCEPTION 'hold_not_found' USING ERRCODE = 'PT404'; END IF;
  g := public.dms_assert_can_manage(h.document_group_id, 'manage_hold');
  IF h.status <> 'active' THEN RAISE EXCEPTION 'hold_already_released'; END IF;
  IF length(btrim(COALESCE(_reason,''))) < 10 THEN RAISE EXCEPTION 'hold_reason_required'; END IF;
  UPDATE public.document_holds SET status = 'released', released_by = auth.uid(), released_at = now() WHERE id = _hold_id;
  PERFORM public.dms_log(h.document_group_id, NULL, 'hold_released',
    jsonb_build_object('hold_id', _hold_id, 'reason', btrim(_reason)));
  RETURN _hold_id;
END $function$;

-- Disposal: proposed by records staff, decided by a different authorised person.
CREATE TABLE public.document_disposal_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  document_group_id uuid NOT NULL REFERENCES public.document_groups(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','approved','rejected','cancelled')),
  reason text NOT NULL,
  retention_until_at_request date,
  retention_policy_code text,
  requested_by uuid NOT NULL,
  requested_at timestamptz NOT NULL DEFAULT now(),
  decided_by uuid,
  decided_at timestamptz,
  decision_note text
);
CREATE INDEX document_disposal_requests_group_idx ON public.document_disposal_requests (document_group_id);
CREATE UNIQUE INDEX document_disposal_requests_one_pending ON public.document_disposal_requests (document_group_id) WHERE status = 'pending';
GRANT SELECT ON public.document_disposal_requests TO authenticated;
GRANT ALL ON public.document_disposal_requests TO service_role;
ALTER TABLE public.document_disposal_requests ENABLE ROW LEVEL SECURITY;
CREATE POLICY document_disposal_requests_read_with_document ON public.document_disposal_requests
  FOR SELECT TO authenticated USING (public.dms_can_view_document(document_group_id));

CREATE OR REPLACE FUNCTION public.dms_disposal_propose(_group_id uuid, _reason text)
 RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE g public.document_groups; _id uuid; _code text;
BEGIN
  g := public.dms_assert_can_manage(_group_id, 'manage_retention');
  IF g.disposition_status = 'disposed' THEN RAISE EXCEPTION 'document_disposed'; END IF;
  IF g.legal_hold_status = 'on_hold' THEN RAISE EXCEPTION 'document_on_legal_hold'; END IF;
  IF g.retention_until IS NULL THEN RAISE EXCEPTION 'retention_not_set'; END IF;
  IF g.retention_until > CURRENT_DATE THEN RAISE EXCEPTION 'retention_period_not_ended'; END IF;
  IF length(btrim(COALESCE(_reason,''))) < 10 THEN RAISE EXCEPTION 'disposal_reason_required'; END IF;
  IF EXISTS (SELECT 1 FROM public.document_disposal_requests WHERE document_group_id = _group_id AND status = 'pending') THEN
    RAISE EXCEPTION 'disposal_already_pending';
  END IF;
  SELECT code INTO _code FROM public.document_retention_policies WHERE id = g.retention_policy_id;
  INSERT INTO public.document_disposal_requests (document_group_id, reason, retention_until_at_request, retention_policy_code, requested_by)
  VALUES (_group_id, btrim(_reason), g.retention_until, _code, auth.uid()) RETURNING id INTO _id;
  UPDATE public.document_groups SET disposition_status = 'pending_disposal', updated_at = now(), updated_by = auth.uid() WHERE id = _group_id;
  PERFORM public.dms_log(_group_id, NULL, 'disposal_proposed', jsonb_build_object('request_id', _id, 'reason', btrim(_reason), 'retention_until', g.retention_until));
  RETURN _id;
END $function$;

CREATE OR REPLACE FUNCTION public.dms_disposal_decide(_request_id uuid, _decision text, _note text)
 RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE r public.document_disposal_requests; g public.document_groups;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not_authenticated'; END IF;
  IF _decision NOT IN ('approved','rejected') THEN RAISE EXCEPTION 'invalid_decision'; END IF;
  SELECT * INTO r FROM public.document_disposal_requests WHERE id = _request_id FOR UPDATE;
  IF r.id IS NULL THEN RAISE EXCEPTION 'disposal_request_not_found' USING ERRCODE = 'PT404'; END IF;
  g := public.dms_assert_can_manage(r.document_group_id, 'delete');
  IF r.status <> 'pending' THEN RAISE EXCEPTION 'disposal_already_decided'; END IF;
  -- Independence: the person who proposed never decides, whatever their level.
  IF r.requested_by = auth.uid() THEN RAISE EXCEPTION 'disposal_needs_second_person'; END IF;
  IF length(btrim(COALESCE(_note,''))) < 10 THEN RAISE EXCEPTION 'disposal_reason_required'; END IF;

  IF _decision = 'approved' THEN
    IF g.legal_hold_status = 'on_hold' THEN RAISE EXCEPTION 'document_on_legal_hold'; END IF;
    IF g.retention_until IS NULL OR g.retention_until > CURRENT_DATE THEN RAISE EXCEPTION 'retention_period_not_ended'; END IF;
    UPDATE public.document_disposal_requests
       SET status = 'approved', decided_by = auth.uid(), decided_at = now(), decision_note = btrim(_note) WHERE id = _request_id;
    -- The record is closed; the stored file is kept so the disposal can be reversed.
    UPDATE public.document_groups
       SET disposition_status = 'disposed', is_deleted = true, document_status = 'archived',
           archived_at = COALESCE(archived_at, now()), archived_by = COALESCE(archived_by, auth.uid()),
           updated_at = now(), updated_by = auth.uid()
     WHERE id = r.document_group_id;
    PERFORM public.dms_log(r.document_group_id, NULL, 'disposed', jsonb_build_object('request_id', _request_id, 'note', btrim(_note)));
  ELSE
    UPDATE public.document_disposal_requests
       SET status = 'rejected', decided_by = auth.uid(), decided_at = now(), decision_note = btrim(_note) WHERE id = _request_id;
    UPDATE public.document_groups SET disposition_status = 'active', updated_at = now(), updated_by = auth.uid()
     WHERE id = r.document_group_id AND disposition_status = 'pending_disposal';
    PERFORM public.dms_log(r.document_group_id, NULL, 'disposal_rejected', jsonb_build_object('request_id', _request_id, 'note', btrim(_note)));
  END IF;
  RETURN _request_id;
END $function$;

-- Restore: a disposed document needs the disposal authority and a reason.
CREATE OR REPLACE FUNCTION public.dms_restore(_group_id uuid, _reason text DEFAULT NULL::text)
 RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE g public.document_groups; _was_disposed boolean;
BEGIN
  g := public.dms_assert_can_manage(_group_id, 'restore');
  _was_disposed := g.disposition_status = 'disposed';
  IF _was_disposed THEN
    IF NOT (public.is_super_admin(auth.uid()) OR public.dms_has('delete')) THEN RAISE EXCEPTION 'forbidden_action_delete'; END IF;
    IF length(btrim(COALESCE(_reason,''))) < 10 THEN RAISE EXCEPTION 'disposal_reason_required'; END IF;
  END IF;
  UPDATE public.document_groups
     SET document_status = 'available', archived_at = NULL, archived_by = NULL, is_deleted = false,
         disposition_status = CASE WHEN _was_disposed THEN 'active' ELSE disposition_status END,
         updated_at = now(), updated_by = auth.uid()
   WHERE id = _group_id;
  PERFORM public.dms_log(_group_id, NULL, CASE WHEN _was_disposed THEN 'disposal_reversed' ELSE 'restored' END,
                         jsonb_build_object('reason', _reason));
  RETURN _group_id;
END; $function$;

REVOKE ALL ON FUNCTION public.dms_place_hold(uuid, text, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.dms_release_hold(uuid, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.dms_disposal_propose(uuid, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.dms_disposal_decide(uuid, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.dms_place_hold(uuid, text, text) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.dms_release_hold(uuid, text) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.dms_disposal_propose(uuid, text) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.dms_disposal_decide(uuid, text, text) TO authenticated, service_role;

-- Detail view: disposal requests, the check result, and one release rule.
CREATE OR REPLACE FUNCTION public.dms_get_document(_group_id uuid)
 RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE result jsonb;
BEGIN
  IF NOT public.dms_can_view_document(_group_id) THEN RAISE EXCEPTION 'forbidden'; END IF;
  SELECT jsonb_build_object(
    'document', to_jsonb(g) - 'metadata' || jsonb_build_object('metadata', COALESCE(g.metadata,'{}'::jsonb)),
    'category', (SELECT to_jsonb(c) FROM public.document_categories c WHERE c.id = g.category_id),
    'type', (SELECT to_jsonb(t) FROM public.document_types t WHERE t.id = g.document_type_id),
    'retention_policy', (SELECT to_jsonb(p) FROM public.document_retention_policies p WHERE p.id = g.retention_policy_id),
    'current_file', (
      SELECT jsonb_build_object(
               'file_upload_id', f.id,
               'version_id', v.id,
               'scan_status', COALESCE(f.scan_status, 'unknown'),
               'is_quarantined', COALESCE(f.is_quarantined, false),
               'scan_provider', f.scan_provider,
               'scanned_at', f.scanned_at,
               'scan_detail', regexp_replace(COALESCE(f.scan_detail,''), '\s*\[sha256:[0-9a-f]+\]', ''),
               'server_fingerprint', substring(f.scan_detail from '\[sha256:([0-9a-f]{64})\]'),
               'released', public.dms_version_scan_clean(v.id)
             )
        FROM public.document_versions v
        LEFT JOIN public.file_uploads f ON f.id = v.file_upload_id
       WHERE v.id = g.current_version_id
    ),
    'versions', COALESCE((SELECT jsonb_agg(to_jsonb(v) || jsonb_build_object(
                                   'scan_status', (SELECT f.scan_status FROM public.file_uploads f WHERE f.id = v.file_upload_id),
                                   'server_fingerprint', (SELECT substring(f.scan_detail from '\[sha256:([0-9a-f]{64})\]') FROM public.file_uploads f WHERE f.id = v.file_upload_id),
                                   'released', public.dms_version_scan_clean(v.id))
                                 ORDER BY v.version DESC)
                            FROM public.document_versions v WHERE v.group_id = g.id), '[]'::jsonb),
    'relationships', COALESCE((SELECT jsonb_agg(to_jsonb(r) ORDER BY r.created_at)
                            FROM public.document_relationships r WHERE r.document_group_id = g.id), '[]'::jsonb),
    'holds', COALESCE((SELECT jsonb_agg(to_jsonb(h) ORDER BY h.placed_at DESC)
                            FROM public.document_holds h WHERE h.document_group_id = g.id), '[]'::jsonb),
    'disposal_requests', COALESCE((SELECT jsonb_agg(to_jsonb(d) ORDER BY d.requested_at DESC)
                            FROM public.document_disposal_requests d WHERE d.document_group_id = g.id), '[]'::jsonb),
    'audit', COALESCE((SELECT jsonb_agg(to_jsonb(l) ORDER BY l.created_at DESC)
                            FROM public.document_action_logs l WHERE l.group_id = g.id), '[]'::jsonb)
  ) INTO result
  FROM public.document_groups g WHERE g.id = _group_id;
  RETURN result;
END; $function$;

-- One release rule everywhere: a positive check, or a file accepted before checking existed.
CREATE OR REPLACE FUNCTION public.dms_version_scan_clean(_version_id uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT COALESCE((
    SELECT f.scan_status IN ('clean','legacy_unverified') AND f.is_quarantined = false
      FROM public.document_versions v
      JOIN public.file_uploads f ON f.id = v.file_upload_id
     WHERE v.id = _version_id), false);
$function$;

-- The stored file of a disposed document cannot be read by anyone.
CREATE OR REPLACE FUNCTION public.dms_storage_path_disposed(_name text)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT EXISTS (SELECT 1 FROM public.document_versions v
                   JOIN public.document_groups g ON g.id = v.group_id
                  WHERE v.storage_path = _name AND g.disposition_status = 'disposed');
$function$;
REVOKE ALL ON FUNCTION public.dms_storage_path_disposed(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.dms_storage_path_disposed(text) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.sec_secure_document_readable(_name text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE uid uuid := auth.uid(); top text; owner uuid; fu record;
BEGIN
  IF uid IS NULL OR _name IS NULL THEN RETURN false; END IF;
  IF public.dms_storage_path_disposed(_name) THEN RETURN false; END IF;  -- disposed: closed to everyone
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

-- A stored file of a document on legal hold, disposed, or accepted as evidence cannot be removed or overwritten.
CREATE OR REPLACE FUNCTION public.dms_storage_path_protected(_name text)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT EXISTS (SELECT 1 FROM public.document_versions v
                   JOIN public.document_groups g ON g.id = v.group_id
                  WHERE v.storage_path = _name
                    AND (g.legal_hold_status = 'on_hold' OR g.disposition_status = 'disposed'
                         OR g.acceptance_status IN ('accepted','conditionally_accepted')));
$function$;
REVOKE ALL ON FUNCTION public.dms_storage_path_protected(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.dms_storage_path_protected(text) TO authenticated, service_role;

DROP POLICY IF EXISTS secure_documents_delete ON storage.objects;
CREATE POLICY secure_documents_delete ON storage.objects FOR DELETE TO authenticated
  USING (bucket_id = 'secure-documents'
         AND (public.is_super_admin(auth.uid()) OR (auth.uid())::text = (storage.foldername(name))[1])
         AND NOT public.dms_storage_path_protected(name));
