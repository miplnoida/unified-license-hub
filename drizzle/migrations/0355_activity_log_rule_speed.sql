-- Same rule as before, resolved once per request instead of once per entry.
DROP POLICY case_regulator_boundary ON public.audit_logs;
CREATE POLICY case_regulator_boundary ON public.audit_logs AS RESTRICTIVE FOR SELECT TO authenticated
 USING ((SELECT public.case_scope_open(auth.uid())) OR (SELECT public.has_permission(auth.uid(),'audit_management','view')) OR user_id=(SELECT auth.uid())
   OR CASE
    WHEN entity_type IN ('application','applications') THEN entity_id IN (SELECT x.id::text FROM public.applications x)
    WHEN entity_type IN ('payment') THEN entity_id IN (SELECT x.id::text FROM public.payments x)
    WHEN entity_type IN ('payment_receipt') THEN entity_id IN (SELECT x.id::text FROM public.payment_receipts x)
    WHEN entity_type IN ('fee_assessment') THEN entity_id IN (SELECT x.id::text FROM public.fee_assessments x)
    WHEN entity_type IN ('document') THEN entity_id IN (SELECT x.id::text FROM public.documents x)
    WHEN entity_type IN ('complaint') THEN entity_id IN (SELECT x.id::text FROM public.complaints x)
    WHEN entity_type IN ('examination','examinations') THEN entity_id IN (SELECT x.id::text FROM public.examinations x)
    WHEN entity_type IN ('enforcement_action','enforcement_actions') THEN entity_id IN (SELECT x.id::text FROM public.enforcement_actions x)
    WHEN entity_type IN ('prudential_assessment') THEN entity_id IN (SELECT x.id::text FROM public.prudential_assessments x)
    WHEN entity_type IN ('prudential_action') THEN entity_id IN (SELECT x.id::text FROM public.prudential_actions x)
    WHEN entity_type IN ('supervisory_plan') THEN entity_id IN (SELECT x.id::text FROM public.supervisory_plan x)
    WHEN entity_type IN ('supervisory_intervention') THEN entity_id IN (SELECT x.id::text FROM public.supervisory_intervention x)
    WHEN entity_type IN ('supervisory_attention') THEN entity_id IN (SELECT x.id::text FROM public.supervisory_attention x)
    WHEN entity_type IN ('supervisory_remediation_action') THEN entity_id IN (SELECT x.id::text FROM public.supervisory_remediation_action x)
    WHEN entity_type IN ('conduct_alert') THEN entity_id IN (SELECT x.id::text FROM public.conduct_alerts x)
    WHEN entity_type IN ('fp_assessment') THEN entity_id IN (SELECT x.id::text FROM public.fp_assessments x)
    ELSE true END);
DROP FUNCTION public.activity_entry_visible(text,uuid);
