-- The default service time is the same for every row: read it once per query instead of once per application.
CREATE OR REPLACE VIEW public.v_application_case_state WITH (security_invoker=true) AS
 WITH base AS (
         SELECT a.id,
            a.application_number,
            a.applicant_id,
            a.entity_id,
            a.license_type,
            a.status,
            a.regulator_id,
            a.submitted_at,
            a.created_at,
            a.updated_at,
            a.priority,
            a.priority_reason,
            a.priority_set_at,
            a.priority_set_by,
            a.assigned_to,
            a.sufficiency_status,
            a.approved_at,
            a.rejected_at,
            a.cancelled_at,
            a.data,
            wi.id AS workflow_instance_id,
            wi.workflow_id,
            wi.started_at AS workflow_started_at,
            wi.paused_at,
            wi.resumed_at,
            wi.total_pause_seconds,
            wi.assigned_role,
            wi.status AS workflow_status,
            st.id AS current_step_id,
            st.name AS current_step_name,
            st.step_order AS current_step_order,
            st.is_terminal AS current_step_is_terminal,
            st.sla_hours AS current_step_sla_hours,
            st.sla_warning_threshold_percent,
            application_open_rfi_count(a.id) AS open_rfi_count,
            application_rfi_pauses_sla(a.id) AS rfi_pauses_sla,
            ( SELECT (count(*))::integer AS count
                   FROM licenses l
                  WHERE (l.application_id = a.id)) AS license_count,
            ( SELECT l.id
                   FROM licenses l
                  WHERE (l.application_id = a.id)
                 LIMIT 1) AS license_id
           FROM ((applications a
             LEFT JOIN workflow_instances wi ON (((wi.entity_type = 'application'::text) AND (wi.entity_id = a.id) AND (wi.status = ANY (ARRAY['active'::text, 'paused'::text])))))
             LEFT JOIN approval_steps st ON ((st.id = wi.current_step_id)))
        ), derived AS (
         SELECT b.id,
            b.application_number,
            b.applicant_id,
            b.entity_id,
            b.license_type,
            b.status,
            b.regulator_id,
            b.submitted_at,
            b.created_at,
            b.updated_at,
            b.priority,
            b.priority_reason,
            b.priority_set_at,
            b.priority_set_by,
            b.assigned_to,
            b.sufficiency_status,
            b.approved_at,
            b.rejected_at,
            b.cancelled_at,
            b.data,
            b.workflow_instance_id,
            b.workflow_id,
            b.workflow_started_at,
            b.paused_at,
            b.resumed_at,
            b.total_pause_seconds,
            b.assigned_role,
            b.workflow_status,
            b.current_step_id,
            b.current_step_name,
            b.current_step_order,
            b.current_step_is_terminal,
            b.current_step_sla_hours,
            b.sla_warning_threshold_percent,
            b.open_rfi_count,
            b.rfi_pauses_sla,
            b.license_count,
            b.license_id,
            COALESCE(app_actor_display_name(b.applicant_id), 'Unknown'::text) AS applicant_name,
            app_applicant_org_name(b.applicant_id) AS applicant_org,
            app_actor_display_name(b.assigned_to) AS owner_name,
            ( SELECT lic.name
                   FROM licensees lic
                  WHERE (lic.id = b.entity_id)) AS entity_name,
                CASE
                    WHEN ((COALESCE((b.data ->> 'application_category'::text), ''::text) = 'post_license'::text) OR (b.data ? 'licensee_id'::text)) THEN 'POST_LICENCE'::text
                    ELSE 'PRE_LICENCE'::text
                END AS application_category,
            COALESCE((b.current_step_sla_hours)::numeric, (SELECT licensing_default_sla_hours())) AS sla_hours,
            COALESCE(b.workflow_started_at, b.submitted_at) AS sla_started_at,
            (b.status = ANY (ARRAY['approved'::text, 'rejected'::text, 'withdrawn'::text, 'cancelled'::text])) AS is_terminal
           FROM base b
        ), timed AS (
         SELECT d.id,
            d.application_number,
            d.applicant_id,
            d.entity_id,
            d.license_type,
            d.status,
            d.regulator_id,
            d.submitted_at,
            d.created_at,
            d.updated_at,
            d.priority,
            d.priority_reason,
            d.priority_set_at,
            d.priority_set_by,
            d.assigned_to,
            d.sufficiency_status,
            d.approved_at,
            d.rejected_at,
            d.cancelled_at,
            d.data,
            d.workflow_instance_id,
            d.workflow_id,
            d.workflow_started_at,
            d.paused_at,
            d.resumed_at,
            d.total_pause_seconds,
            d.assigned_role,
            d.workflow_status,
            d.current_step_id,
            d.current_step_name,
            d.current_step_order,
            d.current_step_is_terminal,
            d.current_step_sla_hours,
            d.sla_warning_threshold_percent,
            d.open_rfi_count,
            d.rfi_pauses_sla,
            d.license_count,
            d.license_id,
            d.applicant_name,
            d.applicant_org,
            d.owner_name,
            d.entity_name,
            d.application_category,
            d.sla_hours,
            d.sla_started_at,
            d.is_terminal,
                CASE
                    WHEN ((d.sla_started_at IS NOT NULL) AND (d.sla_hours IS NOT NULL) AND (d.sla_hours > (0)::numeric)) THEN ((d.sla_started_at + ((d.sla_hours)::double precision * '01:00:00'::interval)) + ((COALESCE(d.total_pause_seconds, 0))::double precision * '00:00:01'::interval))
                    ELSE NULL::timestamp with time zone
                END AS sla_due_at,
            (((d.paused_at IS NOT NULL) AND (d.resumed_at IS NULL)) OR COALESCE(d.rfi_pauses_sla, false)) AS sla_paused
           FROM derived d
        ), staged AS (
         SELECT t.id,
            t.application_number,
            t.applicant_id,
            t.entity_id,
            t.license_type,
            t.status,
            t.regulator_id,
            t.submitted_at,
            t.created_at,
            t.updated_at,
            t.priority,
            t.priority_reason,
            t.priority_set_at,
            t.priority_set_by,
            t.assigned_to,
            t.sufficiency_status,
            t.approved_at,
            t.rejected_at,
            t.cancelled_at,
            t.data,
            t.workflow_instance_id,
            t.workflow_id,
            t.workflow_started_at,
            t.paused_at,
            t.resumed_at,
            t.total_pause_seconds,
            t.assigned_role,
            t.workflow_status,
            t.current_step_id,
            t.current_step_name,
            t.current_step_order,
            t.current_step_is_terminal,
            t.current_step_sla_hours,
            t.sla_warning_threshold_percent,
            t.open_rfi_count,
            t.rfi_pauses_sla,
            t.license_count,
            t.license_id,
            t.applicant_name,
            t.applicant_org,
            t.owner_name,
            t.entity_name,
            t.application_category,
            t.sla_hours,
            t.sla_started_at,
            t.is_terminal,
            t.sla_due_at,
            t.sla_paused,
                CASE
                    WHEN (t.status = 'draft'::text) THEN 'PREPARATION'::text
                    WHEN ((t.status = 'approved'::text) AND (t.license_count > 0)) THEN 'CLOSED'::text
                    WHEN (t.status = 'approved'::text) THEN 'AUTHORISATION'::text
                    WHEN (t.status = ANY (ARRAY['rejected'::text, 'withdrawn'::text, 'cancelled'::text])) THEN 'CLOSED'::text
                    WHEN ((t.open_rfi_count > 0) OR (t.status = ANY (ARRAY['query_raised'::text, 'resubmission_requested'::text, 'info_requested'::text, 'returned_for_correction'::text, 'awaiting_applicant'::text]))) THEN 'AWAITING_APPLICANT'::text
                    WHEN COALESCE(t.current_step_is_terminal, false) THEN 'DECISION'::text
                    WHEN ((t.status = 'submitted'::text) AND (t.sufficiency_status IS NULL)) THEN 'SUBMITTED_INTAKE'::text
                    WHEN (COALESCE(t.sufficiency_status, 'pending'::text) = ANY (ARRAY['pending'::text, 'in_progress'::text])) THEN 'SUFFICIENCY_REVIEW'::text
                    ELSE 'REGULATORY_REVIEW'::text
                END AS stage,
                CASE
                    WHEN t.is_terminal THEN NULL::text
                    WHEN (t.status = 'draft'::text) THEN 'applicant'::text
                    WHEN ((t.open_rfi_count > 0) OR (t.status = ANY (ARRAY['query_raised'::text, 'resubmission_requested'::text, 'info_requested'::text, 'returned_for_correction'::text, 'awaiting_applicant'::text]))) THEN 'applicant'::text
                    ELSE 'regulator'::text
                END AS waiting_on,
                CASE
                    WHEN (t.is_terminal OR (t.sla_due_at IS NULL)) THEN 'unknown'::text
                    WHEN t.sla_paused THEN 'paused'::text
                    WHEN (now() > t.sla_due_at) THEN 'breached'::text
                    WHEN (now() > (t.sla_due_at - ((((t.sla_hours * ((100 - COALESCE(t.sla_warning_threshold_percent, 80)))::numeric) / 100.0))::double precision * '01:00:00'::interval))) THEN 'due_soon'::text
                    ELSE 'on_track'::text
                END AS sla_state
           FROM timed t
        )
 SELECT id,
    application_number,
    applicant_id,
    applicant_name,
    applicant_org,
    entity_id,
    entity_name,
    application_category,
    license_type,
    regulator_id,
    stage,
    replace(initcap(replace(stage, '_'::text, ' '::text)), 'Rfi'::text, 'RFI'::text) AS stage_label,
    status,
    initcap(replace(status, '_'::text, ' '::text)) AS status_label,
    assigned_to AS owner_user_id,
    owner_name,
    assigned_role AS team,
        CASE
            WHEN ((priority_set_at IS NOT NULL) OR (NULLIF(btrim(COALESCE(priority_reason, ''::text)), ''::text) IS NOT NULL)) THEN
            CASE priority
                WHEN 1 THEN 'critical'::text
                WHEN 2 THEN 'high'::text
                WHEN 4 THEN 'low'::text
                WHEN 5 THEN 'deferred'::text
                ELSE 'medium'::text
            END
            WHEN (sla_state = 'breached'::text) THEN 'critical'::text
            WHEN (sla_state = 'due_soon'::text) THEN 'high'::text
            WHEN (waiting_on = 'applicant'::text) THEN 'low'::text
            ELSE 'medium'::text
        END AS priority,
        CASE
            WHEN ((priority_set_at IS NOT NULL) OR (NULLIF(btrim(COALESCE(priority_reason, ''::text)), ''::text) IS NOT NULL)) THEN COALESCE(NULLIF(btrim(COALESCE(priority_reason, ''::text)), ''::text), 'Set by officer'::text)
            WHEN (sla_state = 'breached'::text) THEN 'Service level breached'::text
            WHEN (sla_state = 'due_soon'::text) THEN 'Service level due soon'::text
            WHEN (waiting_on = 'applicant'::text) THEN 'Waiting on applicant'::text
            ELSE 'Normal'::text
        END AS priority_reason,
        CASE
            WHEN ((priority_set_at IS NOT NULL) OR (NULLIF(btrim(COALESCE(priority_reason, ''::text)), ''::text) IS NOT NULL)) THEN 'MANUAL_OVERRIDE'::text
            WHEN (sla_state = ANY (ARRAY['breached'::text, 'due_soon'::text])) THEN 'SLA'::text
            WHEN (waiting_on = 'applicant'::text) THEN 'WORKFLOW'::text
            ELSE 'NORMAL'::text
        END AS priority_source,
    priority AS manual_priority,
    sla_due_at,
    sla_state,
    sla_hours,
    waiting_on,
    sufficiency_status,
    open_rfi_count,
    workflow_instance_id,
    workflow_id,
    current_step_id,
    current_step_name,
    current_step_order,
    current_step_is_terminal,
    license_id,
    license_count,
    is_terminal,
    submitted_at,
    created_at,
    GREATEST(updated_at, COALESCE(submitted_at, created_at)) AS last_activity_at,
    ('/applications/'::text || id) AS canonical_href
   FROM staged s;
