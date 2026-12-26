DROP POLICY case_regulator_boundary ON public.audit_logs;
CREATE POLICY case_regulator_boundary ON public.audit_logs AS RESTRICTIVE FOR SELECT TO authenticated USING ((( SELECT case_scope_open(auth.uid()) AS case_scope_open) OR ( SELECT has_permission(auth.uid(), 'audit_management'::text, 'view'::text) AS has_permission) OR (user_id = ( SELECT auth.uid() AS uid)) OR
CASE
    WHEN (entity_type = ANY (ARRAY['application'::text, 'applications'::text])) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM applications x))
    WHEN (entity_type = 'payment'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM payments x))
    WHEN (entity_type = 'payment_receipt'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM payment_receipts x))
    WHEN (entity_type = 'fee_assessment'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM fee_assessments x))
    WHEN (entity_type = 'document'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM documents x))
    WHEN (entity_type = 'complaint'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM complaints x))
    WHEN (entity_type = ANY (ARRAY['examination'::text, 'examinations'::text])) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM examinations x))
    WHEN (entity_type = ANY (ARRAY['enforcement_action'::text, 'enforcement_actions'::text])) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM enforcement_actions x))
    WHEN (entity_type = 'prudential_assessment'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM prudential_assessments x))
    WHEN (entity_type = 'prudential_action'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM prudential_actions x))
    WHEN (entity_type = 'supervisory_plan'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM supervisory_plan x))
    WHEN (entity_type = 'supervisory_intervention'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM supervisory_intervention x))
    WHEN (entity_type = 'supervisory_attention'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM supervisory_attention x))
    WHEN (entity_type = 'supervisory_remediation_action'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM supervisory_remediation_action x))
    WHEN (entity_type = 'conduct_alert'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM conduct_alerts x))
    WHEN (entity_type = 'fp_assessment'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM fp_assessments x))
    ELSE true
END));
