CREATE OR REPLACE VIEW public.v_return_filing_workflow_state WITH (security_invoker=true) AS
 WITH base AS (
         SELECT f.id AS filing_id,
            f.filing_reference,
            f.entity_id,
            l.name AS entity_name,
            f.return_definition_id,
            d.code AS definition_code,
            d.name AS definition_name,
            COALESCE(o.frequency, d.frequency) AS frequency,
            d.review_sla_days,
            d.requires_declaration,
            f.reporting_period_id,
            p.period_label,
            p.period_start,
            p.period_end,
            p.due_date,
            f.status,
            f.current_version_number,
            f.accepted_version_id,
            f.submitted_at,
            f.accepted_at,
            f.rejected_at,
            f.updated_at,
            f.assigned_reviewer_id AS owner_user_id,
            pr.full_name AS owner_name,
            f.assigned_team AS team,
            cv.id AS current_version_id,
            cv.status AS current_version_status,
            cv.declaration_accepted_at,
            ( SELECT count(*) AS count
                   FROM public.return_filing_validation_results r
                  WHERE r.return_filing_id = f.id AND r.is_blocking) AS blocking_validation_count,
            ( SELECT count(*) AS count
                   FROM public.return_filing_requests rq
                  WHERE rq.return_filing_id = f.id AND rq.status = 'OPEN'::text) AS open_request_count,
            ( SELECT count(*) AS count
                   FROM public.return_filing_form_requirements fr
                  WHERE fr.return_filing_version_id = cv.id AND fr.is_required AND COALESCE(fr.completion_status, ''::text) <> 'COMPLETED'::text) AS incomplete_required_forms
           FROM public.return_filings f
             JOIN public.reporting_periods p ON p.id = f.reporting_period_id
             JOIN public.return_definitions d ON d.id = f.return_definition_id
             LEFT JOIN public.entity_reporting_obligations o ON o.id = f.entity_reporting_obligation_id
             LEFT JOIN public.licensees l ON l.id = f.entity_id
             LEFT JOIN public.profiles pr ON pr.id = f.assigned_reviewer_id
             LEFT JOIN LATERAL ( SELECT v.id,
                    v.status,
                    v.declaration_accepted_at
                   FROM public.return_filing_versions v
                  WHERE v.return_filing_id = f.id
                  ORDER BY v.version_number DESC
                 LIMIT 1) cv ON true
        ), staged AS (
         SELECT b.filing_id,
            b.filing_reference,
            b.entity_id,
            b.entity_name,
            b.return_definition_id,
            b.definition_code,
            b.definition_name,
            b.frequency,
            b.review_sla_days,
            b.requires_declaration,
            b.reporting_period_id,
            b.period_label,
            b.period_start,
            b.period_end,
            b.due_date,
            b.status,
            b.current_version_number,
            b.accepted_version_id,
            b.submitted_at,
            b.accepted_at,
            b.rejected_at,
            b.updated_at,
            b.owner_user_id,
            b.owner_name,
            b.team,
            b.current_version_id,
            b.current_version_status,
            b.declaration_accepted_at,
            b.blocking_validation_count,
            b.open_request_count,
            b.incomplete_required_forms,
                CASE b.status
                    WHEN 'DRAFT'::text THEN 'ENTITY_PREPARATION'::text
                    WHEN 'CORRECTION_REQUESTED'::text THEN 'CORRECTION'::text
                    WHEN 'SUBMITTED'::text THEN 'SUBMITTED_INTAKE'::text
                    WHEN 'UNDER_REVIEW'::text THEN 'REGULATOR_REVIEW'::text
                    WHEN 'ACCEPTED'::text THEN 'CLOSED'::text
                    WHEN 'REJECTED'::text THEN 'CLOSED'::text
                    WHEN 'WITHDRAWN'::text THEN 'CLOSED'::text
                    ELSE 'ENTITY_PREPARATION'::text
                END AS stage,
                CASE b.status
                    WHEN 'DRAFT'::text THEN 'ENTITY'::text
                    WHEN 'CORRECTION_REQUESTED'::text THEN 'ENTITY'::text
                    WHEN 'SUBMITTED'::text THEN 'REGULATOR'::text
                    WHEN 'UNDER_REVIEW'::text THEN
                    CASE
                        WHEN b.open_request_count > 0 THEN 'ENTITY'::text
                        ELSE 'REGULATOR'::text
                    END
                    ELSE 'NOBODY'::text
                END AS waiting_on,
            (b.status <> ALL (ARRAY['ACCEPTED'::text, 'WITHDRAWN'::text, 'REJECTED'::text])) AND b.due_date < CURRENT_DATE AS is_overdue,
            GREATEST(0, COALESCE(b.submitted_at::date, CURRENT_DATE) - b.due_date) AS days_late,
                CASE
                    WHEN b.status = ANY (ARRAY['ACCEPTED'::text, 'REJECTED'::text, 'WITHDRAWN'::text]) THEN NULL::timestamp with time zone
                    WHEN b.status = ANY (ARRAY['SUBMITTED'::text, 'UNDER_REVIEW'::text]) THEN COALESCE(b.submitted_at, b.updated_at) + make_interval(days => COALESCE(b.review_sla_days, 10))
                    ELSE (b.due_date + 1)::timestamp with time zone
                END AS sla_due_at
           FROM base b
        )
 SELECT filing_id,
    filing_reference,
    entity_id,
    entity_name,
    return_definition_id,
    definition_code,
    definition_name,
    frequency,
    review_sla_days,
    requires_declaration,
    reporting_period_id,
    period_label,
    period_start,
    period_end,
    due_date,
    status,
    current_version_number,
    accepted_version_id,
    submitted_at,
    accepted_at,
    rejected_at,
    updated_at,
    owner_user_id,
    owner_name,
    team,
    current_version_id,
    current_version_status,
    declaration_accepted_at,
    blocking_validation_count,
    open_request_count,
    incomplete_required_forms,
    stage,
    waiting_on,
    is_overdue,
    days_late,
    sla_due_at,
        CASE stage
            WHEN 'ENTITY_PREPARATION'::text THEN 'Entity preparation'::text
            WHEN 'CORRECTION'::text THEN 'Correction'::text
            WHEN 'SUBMITTED_INTAKE'::text THEN 'Submitted — intake'::text
            WHEN 'REGULATOR_REVIEW'::text THEN 'Regulator review'::text
            WHEN 'CLOSED'::text THEN 'Closed'::text
            ELSE NULL::text
        END AS stage_label,
        CASE status
            WHEN 'DRAFT'::text THEN 'Draft'::text
            WHEN 'SUBMITTED'::text THEN 'Submitted'::text
            WHEN 'UNDER_REVIEW'::text THEN 'Under review'::text
            WHEN 'CORRECTION_REQUESTED'::text THEN 'Correction requested'::text
            WHEN 'ACCEPTED'::text THEN 'Accepted'::text
            WHEN 'REJECTED'::text THEN 'Rejected'::text
            WHEN 'WITHDRAWN'::text THEN 'Withdrawn'::text
            ELSE status
        END AS status_label,
        CASE
            WHEN sla_due_at IS NULL THEN 'NOT_APPLICABLE'::text
            WHEN sla_due_at < now() THEN 'BREACHED'::text
            WHEN sla_due_at < (now() + '3 days'::interval) THEN 'DUE_SOON'::text
            ELSE 'ON_TRACK'::text
        END AS sla_state,
    blocking_validation_count + open_request_count +
        CASE
            WHEN status = ANY (ARRAY['DRAFT'::text, 'CORRECTION_REQUESTED'::text]) THEN incomplete_required_forms
            ELSE 0::bigint
        END +
        CASE
            WHEN (status = ANY (ARRAY['DRAFT'::text, 'CORRECTION_REQUESTED'::text])) AND requires_declaration AND declaration_accepted_at IS NULL THEN 1
            ELSE 0
        END AS blocker_count,
        CASE
            WHEN status = ANY (ARRAY['ACCEPTED'::text, 'REJECTED'::text, 'WITHDRAWN'::text]) THEN 'NONE'::text
            WHEN sla_due_at IS NOT NULL AND sla_due_at < now() THEN 'CRITICAL'::text
            WHEN is_overdue THEN 'CRITICAL'::text
            WHEN blocking_validation_count > 0 THEN 'HIGH'::text
            WHEN sla_due_at IS NOT NULL AND sla_due_at < (now() + '3 days'::interval) THEN 'HIGH'::text
            WHEN open_request_count > 0 THEN 'MEDIUM'::text
            ELSE 'NORMAL'::text
        END AS priority,
        CASE
            WHEN status = ANY (ARRAY['ACCEPTED'::text, 'REJECTED'::text, 'WITHDRAWN'::text]) THEN 'Filing closed'::text
            WHEN sla_due_at IS NOT NULL AND sla_due_at < now() THEN 'Service level breached'::text
            WHEN is_overdue THEN 'Past the regulatory due date'::text
            WHEN blocking_validation_count > 0 THEN 'Blocking validation findings outstanding'::text
            WHEN sla_due_at IS NOT NULL AND sla_due_at < (now() + '3 days'::interval) THEN 'Service level due within three days'::text
            WHEN open_request_count > 0 THEN 'Open correction request awaiting the entity'::text
            ELSE 'Within service level'::text
        END AS priority_reason,
    GREATEST(updated_at, COALESCE(submitted_at, updated_at)) AS last_activity_at,
        CASE status
            WHEN 'SUBMITTED'::text THEN 'START_REVIEW'::text
            WHEN 'UNDER_REVIEW'::text THEN
            CASE
                WHEN blocking_validation_count > 0 THEN 'RESOLVE_VALIDATION'::text
                WHEN open_request_count > 0 THEN 'AWAIT_ENTITY_RESPONSE'::text
                ELSE 'DECIDE'::text
            END
            WHEN 'CORRECTION_REQUESTED'::text THEN 'AWAIT_ENTITY_CORRECTION'::text
            WHEN 'DRAFT'::text THEN 'AWAIT_ENTITY_SUBMISSION'::text
            ELSE 'NONE'::text
        END AS next_action,
        CASE status
            WHEN 'SUBMITTED'::text THEN 'Start regulatory review'::text
            WHEN 'UNDER_REVIEW'::text THEN
            CASE
                WHEN blocking_validation_count > 0 THEN 'Resolve blocking validation findings'::text
                WHEN open_request_count > 0 THEN 'Awaiting the entity''s response to a correction request'::text
                ELSE 'Accept or reject the filing'::text
            END
            WHEN 'CORRECTION_REQUESTED'::text THEN 'Awaiting corrected submission from the entity'::text
            WHEN 'DRAFT'::text THEN 'Awaiting submission by the entity'::text
            ELSE 'No action required'::text
        END AS next_action_label,
    '/returns/filings/'::text || filing_id::text AS next_action_href,
        CASE status
            WHEN 'SUBMITTED'::text THEN 'returns_management.review'::text
            WHEN 'UNDER_REVIEW'::text THEN
            CASE
                WHEN blocking_validation_count > 0 OR open_request_count > 0 THEN 'returns_management.review'::text
                ELSE 'returns_management.approve'::text
            END
            ELSE NULL::text
        END AS next_action_permission
   FROM staged s;
