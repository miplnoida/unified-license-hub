-- Module 17 (T17-03): legal holds, disposal requests and the activity trail of a document are
-- regulator records. An institution user who may see a document no longer receives them.
CREATE OR REPLACE FUNCTION public.dms_get_document(_group_id uuid)
 RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE result jsonb;
BEGIN
  IF NOT public.dms_can_view_document(_group_id) THEN RAISE EXCEPTION 'forbidden'; END IF;
  SELECT jsonb_build_object(
    'document', to_jsonb(g) - 'metadata' || jsonb_build_object('metadata', COALESCE(g.metadata,'{}'::jsonb))
                || CASE WHEN public.is_super_admin(auth.uid()) OR public.is_doc_staff(auth.uid()) THEN '{}'::jsonb
                        ELSE jsonb_build_object('legal_hold_status', 'none', 'disposition_status', 'active') END,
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
                            FROM public.document_holds h WHERE (public.is_super_admin(auth.uid()) OR public.is_doc_staff(auth.uid())) AND h.document_group_id = g.id), '[]'::jsonb),
    'disposal_requests', COALESCE((SELECT jsonb_agg(to_jsonb(d) ORDER BY d.requested_at DESC)
                            FROM public.document_disposal_requests d WHERE (public.is_super_admin(auth.uid()) OR public.is_doc_staff(auth.uid())) AND d.document_group_id = g.id), '[]'::jsonb),
    'audit', COALESCE((SELECT jsonb_agg(to_jsonb(l) ORDER BY l.created_at DESC)
                            FROM public.document_action_logs l WHERE (public.is_super_admin(auth.uid()) OR public.is_doc_staff(auth.uid())) AND l.group_id = g.id), '[]'::jsonb)
  ) INTO result
  FROM public.document_groups g WHERE g.id = _group_id;
  RETURN result;
END; $function$;


DROP POLICY IF EXISTS document_holds_read_with_document ON public.document_holds;
CREATE POLICY document_holds_read_with_document ON public.document_holds FOR SELECT TO authenticated
  USING ((public.is_super_admin(auth.uid()) OR public.is_doc_staff(auth.uid())) AND public.dms_can_view_document(document_group_id));

DROP POLICY IF EXISTS document_disposal_requests_read_with_document ON public.document_disposal_requests;
CREATE POLICY document_disposal_requests_read_with_document ON public.document_disposal_requests FOR SELECT TO authenticated
  USING ((public.is_super_admin(auth.uid()) OR public.is_doc_staff(auth.uid())) AND public.dms_can_view_document(document_group_id));

DROP POLICY IF EXISTS doc_action_logs_select_via_group ON public.document_action_logs;
CREATE POLICY doc_action_logs_select_via_group ON public.document_action_logs FOR SELECT TO authenticated
  USING (EXISTS (SELECT 1 FROM public.document_groups g
                  WHERE g.id = document_action_logs.group_id
                    AND (g.owner_id = auth.uid()
                         OR ((public.is_super_admin(auth.uid()) OR public.is_doc_staff(auth.uid()))
                             AND public.dms_can_view_document(g.id)))));

REVOKE ALL ON public.document_disposal_requests FROM anon;
REVOKE ALL ON public.file_scan_settings FROM anon;
