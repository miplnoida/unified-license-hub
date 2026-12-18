CREATE OR REPLACE FUNCTION public.application_applicant_activity(_application_id uuid)
RETURNS TABLE (id uuid, action text, created_at timestamptz, actor_kind text, review_level integer)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  WITH app AS (
    SELECT a.id, a.applicant_id
    FROM public.applications a
    WHERE a.id = _application_id
      AND auth.uid() IS NOT NULL
      AND public.can_read_application(auth.uid(), a.id)
  ),
  src AS (
    SELECT l.*, app.applicant_id
    FROM public.audit_logs l JOIN app ON l.entity_type = 'application' AND l.entity_id = app.id::text
    UNION
    SELECT l.*, app.applicant_id
    FROM public.audit_logs l JOIN app ON l.metadata->>'application_id' = app.id::text
  ),
  mapped AS (
    SELECT s.id, s.created_at, s.user_id, s.applicant_id,
      CASE
        WHEN s.action IN ('application.created','application_created') THEN 'application.created'
        WHEN s.action IN ('application.submitted','application_submitted') THEN 'application.submitted'
        WHEN s.action IN ('application.resubmitted','application_resubmitted') THEN 'application.resubmitted'
        WHEN s.action IN ('application.resubmission_requested','resubmission_requested') THEN 'application.resubmission_requested'
        WHEN s.action = 'application.status_changed' AND s.metadata->>'to_status' = 'returned_for_correction' THEN 'application.returned_for_correction'
        WHEN s.action = 'application.status_changed' AND s.metadata->>'to_status' = 'withdrawn' THEN 'application.withdrawn'
        WHEN s.action = 'application_withdrawn' THEN 'application.withdrawn'
        WHEN s.action IN ('application.rfi_raised','application.rfi_responded','application.rfi_closed',
                          'application.info_requested','application.info_request_resolved',
                          'payment.initiated','payment.failed','payment.receipt_generated',
                          'application.approved','workflow.step_completed') THEN s.action
        WHEN s.action IN ('payment.completed','payment_completed') THEN 'payment.completed'
        WHEN s.action IN ('application.rejected','application_rejected') THEN 'application.rejected'
        WHEN s.action IN ('application.cancelled','application_cancelled') THEN 'application.cancelled'
        WHEN s.action = 'application_reinstated_after_appeal' THEN 'application.reinstated_after_appeal'
      END AS action,
      CASE WHEN s.action = 'workflow.step_completed' THEN
        (SELECT st.step_order FROM public.approval_steps st
          WHERE st.id::text = COALESCE(s.old_value->>'step_id', s.metadata->>'step_id'))
      END AS done_order,
      CASE WHEN s.action = 'workflow.step_completed' AND s.old_value->>'step_id' IS NOT NULL THEN
        (SELECT st.step_order FROM public.approval_steps st WHERE st.id::text = s.new_value->>'step_id')
      END AS next_order
    FROM src s
  ),
  safe AS (
    SELECT DISTINCT ON (m.action, date_trunc('second', m.created_at), m.done_order)
      m.id, m.action, m.created_at,
      CASE
        WHEN m.action IN ('workflow.step_completed','payment.completed','application.approved','application.rejected',
                          'application.rfi_raised','application.rfi_closed','application.info_requested',
                          'application.info_request_resolved','application.resubmission_requested',
                          'application.returned_for_correction','application.reinstated_after_appeal') THEN 'regulator'
        WHEN m.action = 'payment.receipt_generated' THEN 'system'
        WHEN m.user_id IS NULL THEN 'system'
        WHEN m.user_id = m.applicant_id THEN 'applicant'
        ELSE 'regulator'
      END AS actor_kind,
      m.done_order AS review_level
    FROM mapped m
    WHERE m.action IS NOT NULL
      AND (m.action <> 'workflow.step_completed'
           OR (m.done_order IS NOT NULL AND (m.next_order IS NULL OR m.next_order > m.done_order)))
    ORDER BY m.action, date_trunc('second', m.created_at), m.done_order, m.created_at
  )
  SELECT s.id, s.action, s.created_at, s.actor_kind, s.review_level
  FROM safe s
  ORDER BY s.created_at DESC, s.id
  LIMIT 500;
$$;

REVOKE ALL ON FUNCTION public.application_applicant_activity(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.application_applicant_activity(uuid) TO authenticated;