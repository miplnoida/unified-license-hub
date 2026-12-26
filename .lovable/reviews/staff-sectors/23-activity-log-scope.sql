-- The activity log holds copies of case records. A member of staff reads an entry about a case record only when they may
-- read that record. Their own actions, configuration entries and people with the audit right or a Super Administrator are unchanged.
CREATE FUNCTION public.activity_entry_visible(_type text,_id uuid) RETURNS boolean
 LANGUAGE sql STABLE SECURITY INVOKER SET search_path TO 'public' AS $f$
 SELECT CASE lower(COALESCE(_type,''))
  WHEN 'application' THEN EXISTS(SELECT 1 FROM public.applications x WHERE x.id=_id)
  WHEN 'applications' THEN EXISTS(SELECT 1 FROM public.applications x WHERE x.id=_id)
  WHEN 'payment' THEN EXISTS(SELECT 1 FROM public.payments x WHERE x.id=_id)
  WHEN 'payment_receipt' THEN EXISTS(SELECT 1 FROM public.payment_receipts x WHERE x.id=_id)
  WHEN 'fee_assessment' THEN EXISTS(SELECT 1 FROM public.fee_assessments x WHERE x.id=_id)
  WHEN 'document' THEN EXISTS(SELECT 1 FROM public.documents x WHERE x.id=_id)
  WHEN 'complaint' THEN EXISTS(SELECT 1 FROM public.complaints x WHERE x.id=_id)
  WHEN 'examination' THEN EXISTS(SELECT 1 FROM public.examinations x WHERE x.id=_id)
  WHEN 'examinations' THEN EXISTS(SELECT 1 FROM public.examinations x WHERE x.id=_id)
  WHEN 'enforcement_action' THEN EXISTS(SELECT 1 FROM public.enforcement_actions x WHERE x.id=_id)
  WHEN 'enforcement_actions' THEN EXISTS(SELECT 1 FROM public.enforcement_actions x WHERE x.id=_id)
  WHEN 'prudential_assessment' THEN EXISTS(SELECT 1 FROM public.prudential_assessments x WHERE x.id=_id)
  WHEN 'prudential_action' THEN EXISTS(SELECT 1 FROM public.prudential_actions x WHERE x.id=_id)
  WHEN 'supervisory_plan' THEN EXISTS(SELECT 1 FROM public.supervisory_plan x WHERE x.id=_id)
  WHEN 'supervisory_intervention' THEN EXISTS(SELECT 1 FROM public.supervisory_intervention x WHERE x.id=_id)
  WHEN 'supervisory_attention' THEN EXISTS(SELECT 1 FROM public.supervisory_attention x WHERE x.id=_id)
  WHEN 'supervisory_remediation_action' THEN EXISTS(SELECT 1 FROM public.supervisory_remediation_action x WHERE x.id=_id)
  WHEN 'conduct_alert' THEN EXISTS(SELECT 1 FROM public.conduct_alerts x WHERE x.id=_id)
  WHEN 'fp_assessment' THEN EXISTS(SELECT 1 FROM public.fp_assessments x WHERE x.id=_id)
  ELSE true END $f$;

CREATE POLICY case_regulator_boundary ON public.audit_logs AS RESTRICTIVE FOR SELECT TO authenticated
 USING ((SELECT public.case_scope_open(auth.uid())) OR (SELECT public.has_permission(auth.uid(),'audit_management','view')) OR user_id=(SELECT auth.uid())
   OR public.activity_entry_visible(entity_type,public.safe_uuid(entity_id)));
REVOKE ALL ON FUNCTION public.activity_entry_visible(text,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.activity_entry_visible(text,uuid) TO authenticated,service_role;
