-- Rollback for migrations 0107_prudential_assessments_risk_of_record, 0108_prudential_risk_of_record_read_models
-- and 0109_prudential_assessment_actor_role_fix (Fix 8 of 12).
-- Run as the database owner. Changes no assessment and deletes no risk-of-record entry.
--
-- Restores the eleven routines to their bodies before Fix 8 (saved in before-0107/) and removes the
-- helpers and readers Fix 8 added.
--
-- KEPT ON PURPOSE (so no record is touched):
--   * prudential_risk_of_record and its entries (starting entries and approvals already published),
--     with its staff-only read rule, its read test prudential_risk_of_record_can_read and its
--     immutability guard - the entries stay readable by staff and unchangeable
--   * prudential_assessment_contributors (who saved which assessment)
--   * prudential_assessments.no_filing_relied_on / no_filing_reason (reasons already recorded stay)
-- After rollback the institution page, list and sector figure again read the latest assessment in
-- any status, approval again needs no review, and the browser again supplies suggestion and snapshot.
-- The screen changes must be reverted with the code, or the workspace will call readers that no
-- longer exist (prudential_risk_of_record_history / _current).

begin;

-- restored from before-0107/entity360_overview.sql
CREATE OR REPLACE FUNCTION public.entity360_overview(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  u uuid := auth.uid();
  res jsonb;
  ent record;
BEGIN
  IF u IS NULL OR NOT public.is_internal_staff(u) THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;
  IF NOT public.e360_section_allowed(u, 'overview') THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;

  SELECT l.id, l.name, l.status, l.public_slug, l.systemic_importance,
         s.name AS sector_name, ss.name AS sub_sector_name, c.name AS category_name,
         st.label AS identity_status, ls.label AS lifecycle_stage, l.party_id,
         l.merged_into_entity_id, l.structure_version
    INTO ent
  FROM public.licensees l
  LEFT JOIN public.sectors s ON s.id = l.sector_id
  LEFT JOIN public.sub_sectors ss ON ss.id = l.sub_sector_id
  LEFT JOIN public.categories c ON c.id = l.category_id
  LEFT JOIN public.entity_identity_statuses st ON st.id = l.identity_status_id
  LEFT JOIN public.lifecycle_stages ls ON ls.id = l.lifecycle_stage_id
  WHERE l.id = _entity_id;

  IF ent.id IS NULL THEN
    RETURN jsonb_build_object('found', false);
  END IF;

  res := jsonb_build_object(
    'found', true,
    'entity', jsonb_build_object(
      'id', ent.id, 'name', ent.name, 'status', ent.status,
      'public_slug', ent.public_slug, 'systemic_importance', ent.systemic_importance,
      'sector', ent.sector_name, 'sub_sector', ent.sub_sector_name, 'category', ent.category_name,
      'identity_status', ent.identity_status, 'lifecycle_stage', ent.lifecycle_stage,
      'party_id', ent.party_id, 'merged_into_entity_id', ent.merged_into_entity_id,
      'structure_version', ent.structure_version),
    'sections', (
      SELECT jsonb_object_agg(sec, public.e360_section_allowed(u, sec))
      FROM unnest(ARRAY['identity','licences','ownership','relationships','governance','fit_and_proper',
        'fit_and_proper_evidence','business_profile','prudential','returns','risk','supervision',
        'market_conduct','aml','aml_confidential','resilience','examinations','enforcement',
        'regulatory_requests','documents','correspondence','timeline','provenance']) sec
    )
  );

  IF public.e360_section_allowed(u,'licences') THEN
    res := res || jsonb_build_object('licences', COALESCE((
      SELECT jsonb_agg(jsonb_build_object('id', li.id, 'license_number', li.license_number,
        'license_type', li.license_type, 'status', li.status, 'issued_at', li.issued_at,
        'valid_until', li.valid_until, 'is_primary', el.is_primary,
        'effective_from', el.effective_from, 'effective_to', el.effective_to)
        ORDER BY el.is_primary DESC NULLS LAST, li.issued_at DESC NULLS LAST)
      FROM public.entity_licenses el JOIN public.licenses li ON li.id = el.license_id
      WHERE el.entity_id = _entity_id), '[]'::jsonb));
  END IF;

  IF public.e360_section_allowed(u,'ownership') THEN
    res := res || jsonb_build_object('ownership_summary', (
      SELECT jsonb_build_object('current_holders', count(*),
        'controllers', count(*) FILTER (WHERE oi.is_controller),
        'ubos', count(*) FILTER (WHERE oi.is_ubo))
      FROM public.ownership_interests oi
      WHERE oi.owned_entity_id = _entity_id AND oi.effective_to IS NULL AND oi.superseded_at IS NULL));
    res := res || jsonb_build_object('governance_summary', (
      SELECT jsonb_build_object('current_appointments', count(*),
        'awaiting_approval', count(*) FILTER (WHERE a.regulatory_approval_status IS DISTINCT FROM 'approved'))
      FROM public.entity_appointments a
      WHERE a.entity_id = _entity_id AND a.effective_to IS NULL AND a.superseded_at IS NULL));
  END IF;

  IF public.e360_section_allowed(u,'fit_and_proper') THEN
    res := res || jsonb_build_object('fp_summary', (
      SELECT jsonb_build_object('total', count(*),
        'open', count(*) FILTER (WHERE f.closed_at IS NULL),
        'determined', count(*) FILTER (WHERE f.determined_at IS NOT NULL))
      FROM public.fp_assessments f WHERE f.licensee_id = _entity_id));
  END IF;

  IF public.e360_section_allowed(u,'returns') THEN
    res := res || jsonb_build_object('returns_summary', (
      SELECT jsonb_build_object(
        'obligations', (SELECT count(*) FROM public.entity_reporting_obligations o
                         WHERE o.entity_id = _entity_id AND lower(o.status) = 'active'),
        'filings', count(*),
        'accepted', count(*) FILTER (WHERE lower(rf.status) = 'accepted'),
        'awaiting_review', count(*) FILTER (WHERE lower(rf.status) IN ('submitted','under_review')),
        'overdue', count(*) FILTER (WHERE lower(rf.status) <> 'accepted' AND p.due_date < current_date))
      FROM public.return_filings rf
      LEFT JOIN public.reporting_periods p ON p.id = rf.reporting_period_id
      WHERE rf.entity_id = _entity_id));
  END IF;

  IF public.e360_section_allowed(u,'risk') THEN
    res := res
      || jsonb_build_object('risk', (
        SELECT jsonb_build_object('overall_rating', r.overall_rating, 'risk_score', r.risk_score,
          'assessment_date', r.assessment_date, 'risk_factors', r.risk_factors)
        FROM public.risk_ratings r WHERE r.entity_id = _entity_id
        ORDER BY r.assessment_date DESC NULLS LAST, r.created_at DESC LIMIT 1))
      || jsonb_build_object('risk_score_current', (
        SELECT jsonb_build_object('score', rs.score, 'band', rs.band, 'period_key', rs.period_key,
          'computed_at', rs.computed_at)
        FROM public.entity_risk_scores rs
        WHERE rs.entity_id = _entity_id AND rs.is_current LIMIT 1));
  END IF;

  IF public.e360_section_allowed(u,'supervision') THEN
    res := res || jsonb_build_object('supervision', jsonb_build_object(
      'assignment', (SELECT jsonb_build_object('supervisor_name', a.supervisor_name, 'team', a.team,
          'supervisory_cycle', a.supervisory_cycle, 'cycle_start', a.cycle_start, 'cycle_end', a.cycle_end)
        FROM public.entity_supervision_assignments a
        WHERE a.entity_id = _entity_id AND a.status = 'active' AND a.effective_to IS NULL
        ORDER BY a.effective_from DESC LIMIT 1),
      'plans', (SELECT count(*) FROM public.supervisory_plans sp WHERE sp.entity_id = _entity_id),
      'open_actions', (SELECT count(*) FROM public.supervisory_plan_actions sa
        JOIN public.supervisory_plans sp ON sp.id = sa.plan_id
        WHERE sp.entity_id = _entity_id AND sa.status <> 'completed')));
  END IF;

  IF public.e360_section_allowed(u,'prudential') THEN
    res := res || jsonb_build_object('prudential', jsonb_build_object(
      'assessments', (SELECT count(*) FROM public.prudential_assessments pa WHERE pa.entity_id = _entity_id),
      'latest_rating', (SELECT pa.overall_rating FROM public.prudential_assessments pa
        WHERE pa.entity_id = _entity_id ORDER BY pa.period_end DESC NULLS LAST LIMIT 1),
      'metrics_reported', (SELECT count(DISTINCT mv.regulatory_metric_id)
        FROM public.return_metric_values mv WHERE mv.entity_id = _entity_id)));
  END IF;

  IF public.e360_section_allowed(u,'market_conduct') THEN
    res := res || jsonb_build_object('market_conduct', jsonb_build_object(
      'complaints', (SELECT count(*) FROM public.complaints c WHERE c.licensee_id = _entity_id),
      'open_complaints', (SELECT count(*) FROM public.complaints c
        WHERE c.licensee_id = _entity_id AND c.closed_at IS NULL),
      'alerts_open', (SELECT count(*) FROM public.conduct_alerts ca
        WHERE ca.licensee_id = _entity_id AND ca.closed_at IS NULL)));
  END IF;

  -- EPIC 4 / AML hardening: the legacy AML block is retired here exactly as it
  -- already is in entity360_section(). It read `aml_assessments` and
  -- `aml_findings` -- historical stores, the second of which no longer exists,
  -- so the overview raised `relation does not exist` for every user allowed the
  -- AML section. AML truth for an entity is served solely by aml_entity_panel()
  -- over the canonical supervisory spine.

  IF public.e360_section_allowed(u,'resilience') THEN
    res := res || jsonb_build_object('resilience', jsonb_build_object(
      'arrangements', (SELECT count(*) FROM public.resilience_arrangements ra
        WHERE ra.entity_id = _entity_id AND ra.status = 'active'),
      'critical_providers', (SELECT count(*) FROM public.resilience_arrangements ra
        WHERE ra.entity_id = _entity_id AND ra.criticality = 'critical' AND ra.status = 'active'),
      'open_incidents', (SELECT count(*) FROM public.resilience_incidents ri
        WHERE ri.entity_id = _entity_id AND ri.status <> 'closed')));
  END IF;

  IF public.e360_section_allowed(u,'examinations') THEN
    res := res || jsonb_build_object('examinations', jsonb_build_object(
      'total', (SELECT count(*) FROM public.examinations e WHERE e.entity_id = _entity_id),
      'in_progress', (SELECT count(*) FROM public.examinations e
        WHERE e.entity_id = _entity_id AND e.closed_at IS NULL),
      'open_findings', (SELECT count(*) FROM public.supervisory_finding sf
        JOIN public.examinations e ON e.id = sf.examination_id
        WHERE e.entity_id = _entity_id
          AND lower(coalesce(sf.status,'')) NOT IN ('closed','withdrawn','superseded'))));
  END IF;

  IF public.e360_section_allowed(u,'enforcement') THEN
    res := res || jsonb_build_object('enforcement', jsonb_build_object(
      'total', (SELECT count(*) FROM public.enforcement_actions ea WHERE ea.entity_id = _entity_id),
      'open', (SELECT count(*) FROM public.enforcement_actions ea
        WHERE ea.entity_id = _entity_id AND ea.closed_at IS NULL)));
  END IF;

  IF public.e360_section_allowed(u,'regulatory_requests') THEN
    res := res || jsonb_build_object('regulatory_requests', jsonb_build_object(
      'total', (SELECT count(*) FROM public.regulatory_requests rr WHERE rr.entity_id = _entity_id),
      'open', (SELECT count(*) FROM public.regulatory_requests rr
        WHERE rr.entity_id = _entity_id AND rr.closed_at IS NULL),
      'change_sets_pending', (SELECT count(*) FROM public.entity_change_sets cs
        WHERE cs.entity_id = _entity_id AND cs.status NOT IN ('applied','rejected'))));
  END IF;

  RETURN res;
END;
$function$
;

;

-- restored from before-0107/prudential_assessment_case.sql
CREATE OR REPLACE FUNCTION public.prudential_assessment_case(_assessment_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
WITH a AS (
  SELECT a.*, l.name AS entity_name, l.sector_id
    FROM public.prudential_assessments a
    JOIN public.licensees l ON l.id = a.entity_id
   WHERE a.id = _assessment_id
),
gaps AS (
  SELECT coalesce(public.prudential_assessment_finalisation_gaps(_assessment_id), ARRAY[]::text[]) AS codes
),
asg AS (
  SELECT supervisor_id, supervisor_name, team
    FROM public.entity_supervision_assignments
   WHERE entity_id = (SELECT entity_id FROM a) AND status = 'active'
   ORDER BY effective_from DESC NULLS LAST LIMIT 1
),
sla AS (
  SELECT sla_days, due_soon_days FROM public.prudential_process_sla_config WHERE work_item_type = 'ASSESSMENT'
),
hdr AS (
  SELECT
    a.*,
    coalesce(a.submitted_at, a.created_at) + make_interval(days => (SELECT sla_days FROM sla)) AS sla_due_at,
    (SELECT codes FROM gaps) AS gap_codes
  FROM a
),
blockers AS (
  SELECT coalesce(jsonb_agg(b), '[]'::jsonb) AS list FROM (
    SELECT jsonb_build_object('code','component_rating_missing',
                              'label','Record a component rating for ' || c,
                              'href','/prudential/assessments/' || _assessment_id::text || '?section=risk') AS b
      FROM unnest((SELECT gap_codes FROM hdr)) AS c
     WHERE (SELECT status FROM hdr) IN ('draft','returned_for_revision')
    UNION ALL
    SELECT jsonb_build_object('code','rationale_required','label','Record the assessment rationale',
                              'href','/prudential/assessments/' || _assessment_id::text || '?section=risk')
     WHERE (SELECT status FROM hdr) IN ('draft','returned_for_revision')
       AND coalesce(btrim((SELECT rationale FROM hdr)), '') = ''
  ) s
),
filing AS (
  SELECT jsonb_build_object(
           'return_filing_id', f.id,
           'filing_reference', f.filing_reference,
           'status', f.status,
           'period_label', rp.period_label,
           'period_end', rp.period_end,
           'accepted_version_id', f.accepted_version_id,
           'accepted_version_number', av.version_number,
           'accepted_at', f.accepted_at,
           'href', '/returns/filings/' || f.id::text
         ) AS obj
    FROM public.return_filings f
    LEFT JOIN public.reporting_periods rp ON rp.id = f.reporting_period_id
    LEFT JOIN public.return_filing_versions av ON av.id = f.accepted_version_id
   WHERE f.id = (SELECT return_filing_id FROM hdr)
),
linked_actions AS (
  SELECT coalesce(jsonb_agg(jsonb_build_object(
           'id', pa.id, 'reference', pa.action_reference, 'title', pa.title,
           'status', pa.status, 'severity', pa.severity, 'due_date', pa.due_date,
           'href', '/prudential/actions?action=' || pa.id::text
         ) ORDER BY pa.created_at DESC), '[]'::jsonb) AS list
    FROM public.prudential_actions pa
   WHERE pa.source_type = 'assessment' AND pa.source_id = _assessment_id
),
related AS (
  SELECT coalesce(jsonb_agg(r), '[]'::jsonb) AS list FROM (
    SELECT jsonb_build_object('kind','return_filing', 'label', coalesce(f.filing_reference, 'Return filing'),
                              'detail', rp.period_label, 'href', '/returns/filings/' || f.id::text) AS r
      FROM public.return_filings f
      LEFT JOIN public.reporting_periods rp ON rp.id = f.reporting_period_id
     WHERE f.id = (SELECT return_filing_id FROM hdr)
    UNION ALL
    SELECT jsonb_build_object('kind','signal','label', 'Breach · ' || b.metric_key,
                              'detail', b.period_label, 'href', '/supervision/breaches?breach=' || b.id::text)
      FROM public.v_prudential_current_breaches b
     WHERE b.entity_id = (SELECT entity_id FROM hdr)
       AND (b.return_filing_id = (SELECT return_filing_id FROM hdr) OR (SELECT return_filing_id FROM hdr) IS NULL)
    UNION ALL
    SELECT jsonb_build_object('kind','supervisory_action','label', pa.action_reference || ' · ' || pa.title,
                              'detail', pa.status, 'href', '/prudential/actions?action=' || pa.id::text)
      FROM public.prudential_actions pa
     WHERE pa.source_type = 'assessment' AND pa.source_id = _assessment_id
    UNION ALL
    SELECT jsonb_build_object('kind','escalation','label', 'Escalation · ' || x.escalation_type,
                              'detail', x.status, 'href', '/prudential/escalations?escalation=' || x.id::text)
      FROM public.prudential_escalations x
     WHERE x.related_type = 'assessment' AND x.related_id = _assessment_id
    UNION ALL
    SELECT jsonb_build_object('kind','examination','label', ex.reference || ' · ' || ex.title,
                              'detail', ex.stage, 'href', '/prudential/examinations/' || ex.id::text)
      FROM public.examinations ex
     WHERE ex.entity_id = (SELECT entity_id FROM hdr) AND ex.closed_at IS NULL
    UNION ALL
    SELECT jsonb_build_object('kind','correspondence','label', coalesce(t.reference, t.subject),
                              'detail', t.status, 'href', '/correspondence/' || t.id::text)
      FROM public.correspondence_threads t
     WHERE t.licensee_id = (SELECT entity_id FROM hdr)
       AND coalesce(t.module, '') IN ('prudential','prudential_supervision')
  ) s
)
SELECT CASE WHEN NOT EXISTS (SELECT 1 FROM hdr) THEN jsonb_build_object('found', false)
ELSE (
  SELECT jsonb_build_object(
    'found', true,
    'generated_at', now(),
    'header', jsonb_build_object(
      'reference', 'PA-ASMT-' || substr(h.id::text, 1, 8),
      'subject', h.entity_name,
      'entity_id', h.entity_id,
      'entity_href', '/entities/' || h.entity_id::text || '?view=prudential',
      'assessment_type', 'CAMELS prudential assessment',
      'period_start', h.period_start,
      'period_end', h.period_end,
      'stage', CASE h.status
                 WHEN 'draft' THEN 'DATA_REVIEW'
                 WHEN 'returned_for_revision' THEN 'RISK_ASSESSMENT'
                 WHEN 'submitted' THEN 'SUPERVISORY_REVIEW'
                 WHEN 'reviewed' THEN 'DECISION'
                 WHEN 'approved' THEN 'ACTION_MONITORING'
                 ELSE 'CLOSED' END,
      'stage_label', CASE h.status
                 WHEN 'draft' THEN 'Data review'
                 WHEN 'returned_for_revision' THEN 'Risk assessment (revision)'
                 WHEN 'submitted' THEN 'Supervisory review'
                 WHEN 'reviewed' THEN 'Decision'
                 WHEN 'approved' THEN 'Action monitoring'
                 ELSE 'Closed' END,
      'status', h.status,
      'status_label', initcap(replace(h.status, '_', ' ')),
      'overall_rating', h.overall_rating,
      'owner_user_id', coalesce(h.reviewed_by, h.created_by, (SELECT supervisor_id FROM asg)),
      'owner_name', coalesce((SELECT full_name FROM public.profiles WHERE id = coalesce(h.reviewed_by, h.created_by)),
                             (SELECT supervisor_name FROM asg)),
      'team', (SELECT team FROM asg),
      'priority', CASE WHEN h.overall_rating ~ '^[45]' THEN 'high'
                       WHEN h.sla_due_at < now() THEN 'high' ELSE 'medium' END,
      'sla_due_at', h.sla_due_at,
      'sla_state', CASE WHEN h.status IN ('approved','closed') THEN 'paused'
                        WHEN h.sla_due_at < now() THEN 'breached'
                        WHEN h.sla_due_at < now() + make_interval(days => (SELECT due_soon_days FROM sla)) THEN 'due_soon'
                        ELSE 'on_track' END,
      'waiting_on', 'regulator',
      'last_activity_at', h.updated_at
    ),
    'blockers', (SELECT list FROM blockers),
    'filing', (SELECT obj FROM filing),
    'linked_actions', (SELECT list FROM linked_actions),
    /*
     * EPR-02 §6 — supervisory rating policy is server-owned. No configured
     * rating methodology exists on this platform, so the read model reports
     * that there is NO automated rating suggestion rather than inventing one.
     * The human rating remains governed by the assessment process.
     */
    'rating_guidance', jsonb_build_object(
      'has_methodology', false,
      'suggested_rating', NULL,
      'basis', NULL,
      'message', 'NO AUTOMATED RATING SUGGESTION',
      'detail', 'No configured supervisory rating methodology exists. The overall rating is a human-governed determination recorded against the component ratings and rationale.'
    ),
    'evidence', jsonb_build_object(
      'return_filing_id', h.return_filing_id,
      'return_filing_version_id', h.return_filing_version_id,
      'available', h.return_filing_id IS NOT NULL
    ),
    'available_actions', (
      CASE h.status
        WHEN 'draft' THEN jsonb_build_array(jsonb_build_object(
          'code','submit','label','Submit for review','to_status','submitted',
          'requires_reason', false, 'permission','prudential_supervision.workflow_action',
          'enabled', jsonb_array_length((SELECT list FROM blockers)) = 0))
        WHEN 'returned_for_revision' THEN jsonb_build_array(jsonb_build_object(
          'code','resubmit','label','Resubmit for review','to_status','submitted',
          'requires_reason', false, 'permission','prudential_supervision.workflow_action',
          'enabled', jsonb_array_length((SELECT list FROM blockers)) = 0))
        WHEN 'submitted' THEN jsonb_build_array(
          jsonb_build_object('code','review','label','Mark reviewed','to_status','reviewed',
            'requires_reason', true, 'permission','prudential_supervision.workflow_action','enabled', true),
          jsonb_build_object('code','return','label','Return for revision','to_status','returned_for_revision',
            'requires_reason', true, 'permission','prudential_supervision.workflow_action','enabled', true))
        WHEN 'reviewed' THEN jsonb_build_array(
          jsonb_build_object('code','approve','label','Approve assessment','to_status','approved',
            'requires_reason', true, 'permission','prudential_supervision.workflow_action','enabled', true),
          jsonb_build_object('code','return','label','Return for revision','to_status','returned_for_revision',
            'requires_reason', true, 'permission','prudential_supervision.workflow_action','enabled', true))
        WHEN 'approved' THEN jsonb_build_array(jsonb_build_object(
          'code','close','label','Close assessment','to_status','closed',
          'requires_reason', true, 'permission','prudential_supervision.workflow_action','enabled', true))
        ELSE '[]'::jsonb END),
    'next_action', CASE h.status
        WHEN 'draft' THEN jsonb_build_object('code','submit','label','Complete and submit the assessment')
        WHEN 'returned_for_revision' THEN jsonb_build_object('code','resubmit','label','Address review comments and resubmit')
        WHEN 'submitted' THEN jsonb_build_object('code','review','label','Review the assessment')
        WHEN 'reviewed' THEN jsonb_build_object('code','approve','label','Take the approval decision')
        WHEN 'approved' THEN jsonb_build_object('code','monitor','label','Monitor the resulting supervisory actions')
        ELSE jsonb_build_object('code','none','label','No further action required') END,
    'completed_steps', (
      SELECT coalesce(jsonb_agg(jsonb_build_object('label', s.label, 'at', s.at)), '[]'::jsonb)
        FROM (
          SELECT 'Assessment opened' AS label, h.created_at AS at
          UNION ALL SELECT 'Submitted for review', h.submitted_at WHERE h.submitted_at IS NOT NULL
          UNION ALL SELECT 'Supervisory review recorded', h.reviewed_at WHERE h.reviewed_at IS NOT NULL
          UNION ALL SELECT 'Approved', h.approved_at WHERE h.approved_at IS NOT NULL
          UNION ALL SELECT 'Closed', h.closed_at WHERE h.closed_at IS NOT NULL
        ) s
    ),
    'review_notes', h.review_notes,
    'related_cases', (SELECT list FROM related)
  )
  FROM hdr h
) END;
$function$
;

;

-- restored from before-0107/prudential_assessment_create.sql
CREATE OR REPLACE FUNCTION public.prudential_assessment_create(_entity_id uuid, _period_start date, _period_end date, _return_filing_id uuid DEFAULT NULL::uuid, _return_filing_version_id uuid DEFAULT NULL::uuid, _ratings jsonb DEFAULT '{}'::jsonb, _rationale text DEFAULT NULL::text, _signal_snapshot jsonb DEFAULT '{}'::jsonb, _auto_suggested_rating text DEFAULT NULL::text)
 RETURNS prudential_assessments
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_row public.prudential_assessments; v_period uuid; v_legacy uuid;
BEGIN
  PERFORM public.prudential_enforce('record_camels_assessment', _entity_id);
  IF _entity_id IS NULL OR _period_start IS NULL OR _period_end IS NULL THEN
    RAISE EXCEPTION 'entity and assessment period are required' USING ERRCODE='22023';
  END IF;
  IF _return_filing_id IS NOT NULL THEN
    SELECT reporting_period_id, legacy_return_filed_id INTO v_period, v_legacy
    FROM public.return_filings WHERE id = _return_filing_id;
  END IF;
  INSERT INTO public.prudential_assessments(
    entity_id, return_id, return_filing_id, return_filing_version_id, reporting_period_id,
    period_start, period_end, ratings, rationale, signal_snapshot, auto_suggested_rating, status, created_by)
  VALUES (_entity_id, v_legacy, _return_filing_id, _return_filing_version_id, v_period,
    _period_start, _period_end, COALESCE(_ratings,'{}'::jsonb), _rationale,
    COALESCE(_signal_snapshot,'{}'::jsonb), _auto_suggested_rating, 'draft', auth.uid())
  RETURNING * INTO v_row;
  PERFORM public.prudential_audit_event('prudential_assessment_created','prudential_assessment',v_row.id,
    NULL, to_jsonb(v_row), jsonb_build_object('entity_id',_entity_id,'return_filing_id',_return_filing_id), _rationale, 'CREATE');
  RETURN v_row;
END; $function$
;

;

-- restored from before-0107/prudential_assessment_save_draft.sql
CREATE OR REPLACE FUNCTION public.prudential_assessment_save_draft(_assessment_id uuid, _patch jsonb)
 RETURNS prudential_assessments
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_before public.prudential_assessments; v_after public.prudential_assessments; v_clean jsonb;
BEGIN
  SELECT * INTO v_before FROM public.prudential_assessments WHERE id = _assessment_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'assessment % not found', _assessment_id USING ERRCODE='P0002'; END IF;
  PERFORM public.prudential_enforce('record_camels_assessment', v_before.entity_id);
  IF v_before.status NOT IN ('draft','returned_for_revision') THEN
    RAISE EXCEPTION 'assessment % is not editable in status %', _assessment_id, v_before.status USING ERRCODE='55000';
  END IF;
  v_clean := COALESCE(_patch,'{}'::jsonb) - 'id' - 'status' - 'entity_id' - 'created_by'
    - 'approved_by' - 'approved_at' - 'reviewed_by' - 'reviewed_at' - 'submitted_at' - 'closed_at' - 'created_at' - 'updated_at';
  v_clean := jsonb_strip_nulls(jsonb_build_object(
    'overall_rating', v_clean->>'overall_rating',
    'ratings', v_clean->'ratings',
    'rationale', v_clean->>'rationale',
    'evidence_refs', v_clean->'evidence_refs',
    'conclusion', v_clean->>'conclusion',
    'recommended_response', v_clean->>'recommended_response',
    'override_reason', v_clean->>'override_reason',
    'auto_suggested_rating', v_clean->>'auto_suggested_rating',
    'signal_snapshot', v_clean->'signal_snapshot',
    'period_start', v_clean->>'period_start',
    'period_end', v_clean->>'period_end',
    'return_filing_id', v_clean->>'return_filing_id',
    'return_filing_version_id', v_clean->>'return_filing_version_id'));
  IF (v_clean ? 'overall_rating')
     AND v_before.auto_suggested_rating IS NOT NULL
     AND (v_clean->>'overall_rating') IS DISTINCT FROM v_before.auto_suggested_rating THEN
    PERFORM public.prudential_require_rationale(COALESCE(v_clean->>'override_reason', v_before.override_reason), 10, 'override justification');
  END IF;
  UPDATE public.prudential_assessments a
  SET overall_rating = COALESCE(v_clean->>'overall_rating', a.overall_rating),
      ratings = COALESCE(v_clean->'ratings', a.ratings),
      rationale = COALESCE(v_clean->>'rationale', a.rationale),
      evidence_refs = COALESCE(v_clean->'evidence_refs', a.evidence_refs),
      conclusion = COALESCE(v_clean->>'conclusion', a.conclusion),
      recommended_response = COALESCE(v_clean->>'recommended_response', a.recommended_response),
      override_reason = COALESCE(v_clean->>'override_reason', a.override_reason),
      auto_suggested_rating = COALESCE(v_clean->>'auto_suggested_rating', a.auto_suggested_rating),
      signal_snapshot = COALESCE(v_clean->'signal_snapshot', a.signal_snapshot),
      period_start = COALESCE((v_clean->>'period_start')::date, a.period_start),
      period_end = COALESCE((v_clean->>'period_end')::date, a.period_end),
      return_filing_id = COALESCE((v_clean->>'return_filing_id')::uuid, a.return_filing_id),
      return_filing_version_id = COALESCE((v_clean->>'return_filing_version_id')::uuid, a.return_filing_version_id),
      updated_at = now()
  WHERE a.id = _assessment_id
  RETURNING * INTO v_after;
  PERFORM public.prudential_audit_event('prudential_assessment_draft_saved','prudential_assessment',_assessment_id,
    to_jsonb(v_before), to_jsonb(v_after), jsonb_build_object('entity_id',v_before.entity_id), v_after.rationale, 'UPDATE');
  RETURN v_after;
END; $function$
;

;

-- restored from before-0107/prudential_assessment_transition.sql
CREATE OR REPLACE FUNCTION public.prudential_assessment_transition(_assessment_id uuid, _to_status text, _reason text DEFAULT NULL::text)
 RETURNS prudential_assessments
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_before public.prudential_assessments; v_after public.prudential_assessments; v_uid uuid := auth.uid();
BEGIN
  SELECT * INTO v_before FROM public.prudential_assessments WHERE id = _assessment_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'assessment % not found', _assessment_id USING ERRCODE='P0002'; END IF;
  IF _to_status NOT IN ('submitted','reviewed','returned_for_revision','approved','closed') THEN
    RAISE EXCEPTION 'unsupported assessment transition target %', _to_status USING ERRCODE='22023';
  END IF;

  IF _to_status = 'submitted' THEN
    PERFORM public.prudential_enforce('record_camels_assessment', v_before.entity_id);
    IF v_before.status NOT IN ('draft','returned_for_revision') THEN
      RAISE EXCEPTION 'cannot submit assessment in status %', v_before.status USING ERRCODE='55000'; END IF;
  ELSE
    PERFORM public.prudential_enforce('workflow_action', v_before.entity_id);
    IF _to_status IN ('reviewed','returned_for_revision') AND v_before.status <> 'submitted' THEN
      RAISE EXCEPTION 'assessment must be submitted before review (current %)', v_before.status USING ERRCODE='55000'; END IF;
    IF _to_status = 'approved' AND v_before.status NOT IN ('submitted','reviewed') THEN
      RAISE EXCEPTION 'assessment must be submitted or reviewed before approval (current %)', v_before.status USING ERRCODE='55000'; END IF;
    IF _to_status = 'closed' AND v_before.status <> 'approved' THEN
      RAISE EXCEPTION 'only approved assessments can be closed (current %)', v_before.status USING ERRCODE='55000'; END IF;
    IF _to_status = 'approved' AND v_before.created_by IS NOT NULL AND v_before.created_by = v_uid THEN
      RAISE EXCEPTION 'the assessment author cannot approve their own assessment' USING ERRCODE='42501'; END IF;
  END IF;

  IF _to_status IN ('returned_for_revision','approved','closed') THEN
    PERFORM public.prudential_require_rationale(_reason, 10, 'decision rationale');
  END IF;

  UPDATE public.prudential_assessments a
  SET status = _to_status,
      submitted_at = CASE WHEN _to_status='submitted' THEN now() ELSE a.submitted_at END,
      reviewed_at = CASE WHEN _to_status IN ('reviewed','returned_for_revision') THEN now() ELSE a.reviewed_at END,
      reviewed_by = CASE WHEN _to_status IN ('reviewed','returned_for_revision') THEN v_uid ELSE a.reviewed_by END,
      approved_at = CASE WHEN _to_status='approved' THEN now() ELSE a.approved_at END,
      approved_by = CASE WHEN _to_status='approved' THEN v_uid ELSE a.approved_by END,
      closed_at = CASE WHEN _to_status='closed' THEN now() ELSE a.closed_at END,
      review_notes = COALESCE(_reason, a.review_notes),
      updated_at = now()
  WHERE a.id = _assessment_id
  RETURNING * INTO v_after;

  PERFORM public.prudential_audit_event('prudential_assessment_'||_to_status,'prudential_assessment',_assessment_id,
    to_jsonb(v_before), to_jsonb(v_after),
    jsonb_build_object('entity_id',v_before.entity_id,'from_status',v_before.status,'to_status',_to_status),
    _reason,
    CASE WHEN _to_status='approved' THEN 'APPROVE'::public.compliance_audit_action
         WHEN _to_status='returned_for_revision' THEN 'REJECT'::public.compliance_audit_action
         ELSE 'WORKFLOW_TRANSITION'::public.compliance_audit_action END);
  RETURN v_after;
END; $function$
;

;

-- restored from before-0107/prudential_component_rating_save.sql
CREATE OR REPLACE FUNCTION public.prudential_component_rating_save(_assessment_id uuid, _component_code text, _rating text, _narrative text DEFAULT NULL::text, _component_id uuid DEFAULT NULL::uuid, _evidence jsonb DEFAULT '[]'::jsonb, _auto_suggested_rating text DEFAULT NULL::text, _suggestion_source jsonb DEFAULT NULL::jsonb, _override_justification text DEFAULT NULL::text)
 RETURNS prudential_assessment_component_ratings
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_a public.prudential_assessments; v_before public.prudential_assessment_component_ratings; v_after public.prudential_assessment_component_ratings;
BEGIN
  SELECT * INTO v_a FROM public.prudential_assessments WHERE id = _assessment_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'assessment % not found', _assessment_id USING ERRCODE='P0002'; END IF;
  PERFORM public.prudential_enforce('record_camels_assessment', v_a.entity_id);
  IF v_a.status NOT IN ('draft','returned_for_revision','submitted') THEN
    RAISE EXCEPTION 'component ratings cannot change once the assessment is %', v_a.status USING ERRCODE='55000';
  END IF;
  IF _rating IS NOT NULL THEN
    PERFORM public.prudential_require_rationale(_narrative, 10, 'component narrative');
  END IF;
  IF _auto_suggested_rating IS NOT NULL AND _rating IS NOT NULL AND _rating <> _auto_suggested_rating THEN
    PERFORM public.prudential_require_rationale(_override_justification, 10, 'override justification');
  END IF;

  SELECT * INTO v_before FROM public.prudential_assessment_component_ratings
   WHERE assessment_id = _assessment_id AND component_code = _component_code;

  IF v_before.id IS NULL THEN
    INSERT INTO public.prudential_assessment_component_ratings(
      assessment_id, component_id, component_code, rating, narrative, evidence,
      auto_suggested_rating, suggestion_source, override_justification, created_by, updated_by)
    VALUES (_assessment_id, _component_id, _component_code, _rating, _narrative, COALESCE(_evidence,'[]'::jsonb),
      _auto_suggested_rating, _suggestion_source, _override_justification, auth.uid(), auth.uid())
    RETURNING * INTO v_after;
  ELSE
    UPDATE public.prudential_assessment_component_ratings r
    SET component_id = COALESCE(_component_id, r.component_id),
        rating = _rating,
        narrative = COALESCE(_narrative, r.narrative),
        evidence = COALESCE(_evidence, r.evidence),
        auto_suggested_rating = COALESCE(_auto_suggested_rating, r.auto_suggested_rating),
        suggestion_source = COALESCE(_suggestion_source, r.suggestion_source),
        override_justification = COALESCE(_override_justification, r.override_justification),
        updated_by = auth.uid(), updated_at = now()
    WHERE r.id = v_before.id
    RETURNING * INTO v_after;
  END IF;

  PERFORM public.prudential_audit_event('prudential_component_rating_saved','prudential_assessment',_assessment_id,
    to_jsonb(v_before), to_jsonb(v_after),
    jsonb_build_object('entity_id',v_a.entity_id,'component_code',_component_code), COALESCE(_override_justification,_narrative), 'UPDATE');
  RETURN v_after;
END; $function$
;

;

-- restored from before-0107/prudential_entity_state.sql
CREATE OR REPLACE FUNCTION public.prudential_entity_state(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
WITH q AS (
  SELECT * FROM public.prudential_work_queue(_entity_id => _entity_id, _limit => 100000)
),
asg AS (
  SELECT supervisor_id, supervisor_name, team, supervisory_cycle, cycle_start, cycle_end
    FROM public.entity_supervision_assignments
   WHERE entity_id = _entity_id AND status = 'active'
   ORDER BY effective_from DESC NULLS LAST LIMIT 1
),
latest_assessment AS (
  SELECT id, status, overall_rating, period_end, approved_at, updated_at
    FROM public.prudential_assessments
   WHERE entity_id = _entity_id
   ORDER BY coalesce(period_end, created_at::date) DESC, updated_at DESC LIMIT 1
),
latest_period AS (
  SELECT rp.period_label, rp.period_end, f.id AS filing_id, f.filing_reference AS reference
    FROM public.return_filings f
    JOIN public.reporting_periods rp ON rp.id = f.reporting_period_id
   WHERE f.entity_id = _entity_id AND upper(f.status) = 'ACCEPTED'
   ORDER BY rp.period_end DESC LIMIT 1
)
SELECT jsonb_build_object(
  'entity_id', _entity_id,
  'generated_at', now(),
  'allowed', public.can_read_prudential_entity(auth.uid(), _entity_id),
  'overall_rating', (SELECT overall_rating FROM latest_assessment),
  'latest_accepted_period', (SELECT jsonb_build_object('period_label', period_label, 'period_end', period_end,
                                                       'filing_id', filing_id, 'reference', reference)
                               FROM latest_period),
  'signals', jsonb_build_object(
    'breaches', (SELECT count(*) FROM q WHERE work_item_type = 'BREACH'),
    'unacknowledged_breaches', (SELECT count(*) FROM q WHERE work_item_type = 'BREACH' AND status = 'unacknowledged'),
    'ewis', (SELECT count(*) FROM q WHERE work_item_type = 'EWI'),
    'stress_events', (SELECT count(*) FROM q WHERE work_item_type = 'STRESS_EVENT')
  ),
  'actions', jsonb_build_object(
    'open', (SELECT count(*) FROM q WHERE work_item_type = 'SUPERVISORY_ACTION'),
    'overdue', (SELECT count(*) FROM q WHERE work_item_type = 'SUPERVISORY_ACTION' AND sla_state = 'breached'),
    'awaiting_review', (SELECT count(*) FROM q WHERE work_item_type = 'SUPERVISORY_ACTION' AND detail->>'review_status' = 'awaiting_review')
  ),
  'escalations_open', (SELECT count(*) FROM q WHERE work_item_type = 'ESCALATION'),
  'plan_actions_open', (SELECT count(*) FROM q WHERE work_item_type = 'PLAN_ACTION'),
  'examinations_active', (SELECT count(*) FROM q WHERE work_item_type = 'EXAMINATION'),
  'current_assessment', (SELECT jsonb_build_object('id', id, 'status', status, 'overall_rating', overall_rating,
                                                   'period_end', period_end, 'approved_at', approved_at)
                           FROM latest_assessment),
  'supervisor', (SELECT jsonb_build_object('user_id', supervisor_id, 'name', supervisor_name, 'team', team,
                                           'cycle', supervisory_cycle, 'cycle_start', cycle_start, 'cycle_end', cycle_end)
                   FROM asg),
  'next_required_action', (SELECT jsonb_build_object(
                                   'work_item_type', work_item_type, 'work_item_id', work_item_id,
                                   'label', next_action_label, 'href', next_action_href,
                                   'permission', next_action_permission, 'title', title,
                                   'sla_due_at', sla_due_at, 'sla_state', sla_state, 'priority', priority)
                             FROM q
                            ORDER BY CASE priority WHEN 'critical' THEN 0 WHEN 'high' THEN 1 WHEN 'medium' THEN 2 ELSE 3 END,
                                     CASE sla_state WHEN 'breached' THEN 0 WHEN 'due_soon' THEN 1 ELSE 2 END,
                                     sla_due_at NULLS LAST
                            LIMIT 1),
  'work_items', coalesce((SELECT jsonb_agg(jsonb_build_object(
                             'work_item_type', work_item_type, 'work_item_id', work_item_id,
                             'title', title, 'reference', reference, 'stage_label', stage_label,
                             'status_label', status_label, 'priority', priority, 'sla_due_at', sla_due_at,
                             'sla_state', sla_state, 'owner_name', owner_name,
                             'next_action_label', next_action_label, 'next_action_href', next_action_href,
                             'detail', detail))
                            FROM q), '[]'::jsonb)
);
$function$
;

;

-- restored from before-0107/prudential_entity_universe.sql
CREATE OR REPLACE FUNCTION public.prudential_entity_universe(_sector_id uuid DEFAULT NULL::uuid, _status text DEFAULT NULL::text, _search text DEFAULT NULL::text)
 RETURNS TABLE(entity_id uuid, entity_name text, status text, sector_id uuid, sub_sector_id uuid, category_id uuid, license_id text, assigned_supervisor_id uuid, systemic_importance text, latest_filing_id uuid, latest_filing_reference text, latest_period_label text, latest_period_end date, latest_filing_status text, latest_submitted_at timestamp with time zone, latest_accepted_filing_id uuid, latest_accepted_period_end date, breach_count bigint, worst_breach text, open_ewi bigint, open_actions bigint, overdue_actions bigint, open_escalations bigint, stress_open bigint, latest_rating text, latest_rating_status text)
 LANGUAGE plpgsql
 STABLE
 SET search_path TO 'public'
 SET plan_cache_mode TO 'force_custom_plan'
AS $function$
BEGIN
  RETURN QUERY
  WITH ent AS (
    SELECT l.id, l.name, l.status, l.sector_id, l.sub_sector_id, l.category_id,
           l.license_id::text AS license_id, l.assigned_supervisor_id, l.systemic_importance
      FROM public.licensees l
     WHERE (_sector_id IS NULL OR l.sector_id = _sector_id)
       AND (_status IS NULL OR l.status = _status)
       AND (_search IS NULL OR l.name ILIKE '%' || _search || '%')
  ),
  latest AS (
    SELECT DISTINCT ON (w.entity_id)
           w.entity_id, w.filing_id, w.filing_reference, w.period_label,
           w.period_end, w.status, w.submitted_at
      FROM public.v_return_filing_workflow_state w
      JOIN ent ON ent.id = w.entity_id
     WHERE w.status <> 'WITHDRAWN'
     ORDER BY w.entity_id, w.period_end DESC NULLS LAST, w.updated_at DESC NULLS LAST
  ),
  latest_accepted AS (
    SELECT DISTINCT ON (w.entity_id) w.entity_id, w.filing_id, w.period_end
      FROM public.v_return_filing_workflow_state w
      JOIN ent ON ent.id = w.entity_id
     WHERE w.status = 'ACCEPTED'
     ORDER BY w.entity_id, w.period_end DESC NULLS LAST
  ),
  breach AS (
    SELECT b.entity_id,
           count(*) AS breach_count,
           min(CASE lower(coalesce(b.risk_level, b.level, ''))
                 WHEN 'red' THEN 1 WHEN 'breach' THEN 1 WHEN 'critical' THEN 1 WHEN 'high' THEN 1
                 WHEN 'amber' THEN 2 WHEN 'warn' THEN 2 WHEN 'warning' THEN 2 WHEN 'medium' THEN 2
                 ELSE 3 END) AS worst_rank
      FROM public.v_prudential_current_breaches b
      JOIN ent ON ent.id = b.entity_id
     GROUP BY b.entity_id
  ),
  ewi AS (
    SELECT a.entity_id, count(*) AS open_ewi
      FROM public.prudential_ewi_alerts a
      JOIN ent ON ent.id = a.entity_id
     WHERE a.status = 'open'
     GROUP BY a.entity_id
  ),
  acts AS (
    SELECT a.entity_id,
           count(*) FILTER (WHERE a.status IN ('open','in_progress','overdue')) AS open_actions,
           count(*) FILTER (WHERE a.status = 'overdue') AS overdue_actions
      FROM public.prudential_actions a
      JOIN ent ON ent.id = a.entity_id
     GROUP BY a.entity_id
  ),
  esc AS (
    SELECT e.entity_id, count(*) AS open_escalations
      FROM public.prudential_escalations e
      JOIN ent ON ent.id = e.entity_id
     WHERE e.status IN ('open','under_review')
     GROUP BY e.entity_id
  ),
  stress AS (
    SELECT s.entity_id, count(*) AS stress_open
      FROM public.prudential_stress_events s
      JOIN ent ON ent.id = s.entity_id
     WHERE s.resolved_at IS NULL
     GROUP BY s.entity_id
  ),
  rated AS (
    SELECT DISTINCT ON (a.entity_id) a.entity_id, a.overall_rating, a.status
      FROM public.prudential_assessments a
      JOIN ent ON ent.id = a.entity_id
     WHERE a.status IN ('submitted','reviewed','approved','closed')
     ORDER BY a.entity_id,
              CASE WHEN a.status IN ('approved','closed') THEN 0 ELSE 1 END,
              coalesce(a.approved_at, a.reviewed_at, a.submitted_at, a.created_at) DESC
  )
  SELECT ent.id, ent.name, ent.status, ent.sector_id, ent.sub_sector_id, ent.category_id,
         ent.license_id, ent.assigned_supervisor_id, ent.systemic_importance,
         latest.filing_id, latest.filing_reference, latest.period_label, latest.period_end,
         latest.status, latest.submitted_at,
         latest_accepted.filing_id, latest_accepted.period_end,
         COALESCE(breach.breach_count, 0),
         CASE breach.worst_rank WHEN 1 THEN 'red' WHEN 2 THEN 'amber' WHEN 3 THEN 'green' ELSE NULL END,
         COALESCE(ewi.open_ewi, 0),
         COALESCE(acts.open_actions, 0),
         COALESCE(acts.overdue_actions, 0),
         COALESCE(esc.open_escalations, 0),
         COALESCE(stress.stress_open, 0),
         rated.overall_rating, rated.status
    FROM ent
    LEFT JOIN latest ON latest.entity_id = ent.id
    LEFT JOIN latest_accepted ON latest_accepted.entity_id = ent.id
    LEFT JOIN breach ON breach.entity_id = ent.id
    LEFT JOIN ewi ON ewi.entity_id = ent.id
    LEFT JOIN acts ON acts.entity_id = ent.id
    LEFT JOIN esc ON esc.entity_id = ent.id
    LEFT JOIN stress ON stress.entity_id = ent.id
    LEFT JOIN rated ON rated.entity_id = ent.id
   ORDER BY ent.name;
END;
$function$
;

;

-- restored from before-0107/prudential_sector_risk.sql
CREATE OR REPLACE FUNCTION public.prudential_sector_risk(_lookback_days integer DEFAULT 365)
 RETURNS TABLE(sector_id uuid, sector_name text, entity_count integer, ratio_breaches integer, severe_ewi integer, adverse_assessments integer, group_risk_signals integer, open_actions integer, evidence_count integer, score numeric, band text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _since timestamptz := now() - make_interval(days => GREATEST(COALESCE(_lookback_days, 365), 1));
BEGIN
  IF auth.uid() IS NULL
     OR NOT public.user_has_permission(auth.uid(), 'prudential_supervision', 'view') THEN
    RAISE EXCEPTION 'insufficient_privilege: prudential_supervision.view required'
      USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  WITH ent AS (
    SELECT l.id, l.sector_id
    FROM public.licensees l
    WHERE l.sector_id IS NOT NULL
  ),
  breaches AS (
    SELECT e.sector_id, count(*)::int AS n
    FROM public.return_threshold_breaches b
    JOIN public.returns_filed rf ON rf.id = b.return_id
    JOIN ent e ON e.id = rf.entity_id
    WHERE b.detected_at >= _since
      AND b.acknowledged_at IS NULL
      AND (lower(COALESCE(b.level, '')) IN ('breach', 'critical', 'high')
           OR lower(COALESCE(b.risk_level, '')) IN ('high', 'critical'))
    GROUP BY e.sector_id
  ),
  ewi AS (
    SELECT e.sector_id, count(*)::int AS n
    FROM public.prudential_ewi_alerts a
    JOIN ent e ON e.id = a.entity_id
    WHERE a.executed_at >= _since
      AND lower(COALESCE(a.severity, '')) IN ('high', 'critical')
      AND lower(COALESCE(a.status, '')) NOT IN ('closed', 'resolved', 'dismissed', 'cancelled', 'false_positive')
    GROUP BY e.sector_id
  ),
  assess AS (
    SELECT e.sector_id, count(*)::int AS n
    FROM public.prudential_assessments pa
    JOIN ent e ON e.id = pa.entity_id
    WHERE pa.created_at >= _since
      AND upper(COALESCE(pa.overall_rating, '')) IN ('4', '5', 'HIGH', 'CRITICAL', 'ADVERSE', 'UNSATISFACTORY')
    GROUP BY e.sector_id
  ),
  grp AS (
    SELECT DISTINCT e.sector_id, gm.group_id, gs.band
    FROM public.group_risk_scores gs
    JOIN public.financial_group_members gm ON gm.group_id = gs.group_id
    JOIN ent e ON e.id = gm.licensee_id
    WHERE gs.is_current
      AND lower(COALESCE(gs.band, '')) IN ('high', 'critical')
      AND (gm.end_date IS NULL OR gm.end_date >= current_date)
  ),
  grp_agg AS (
    SELECT g.sector_id, count(*)::int AS n FROM grp g GROUP BY g.sector_id
  ),
  acts AS (
    SELECT e.sector_id, count(*)::int AS n
    FROM public.prudential_actions pact
    JOIN ent e ON e.id = pact.entity_id
    WHERE lower(COALESCE(pact.severity, '')) IN ('high', 'critical')
      AND lower(COALESCE(pact.status, '')) NOT IN ('closed', 'cancelled', 'completed', 'withdrawn')
    GROUP BY e.sector_id
  ),
  base AS (
    SELECT s.id AS sector_id,
           s.name AS sector_name,
           (SELECT count(*) FROM ent e WHERE e.sector_id = s.id)::int AS entity_count,
           COALESCE(breaches.n, 0) AS ratio_breaches,
           COALESCE(ewi.n, 0) AS severe_ewi,
           COALESCE(assess.n, 0) AS adverse_assessments,
           COALESCE(grp_agg.n, 0) AS group_risk_signals,
           COALESCE(acts.n, 0) AS open_actions
    FROM public.sectors s
    LEFT JOIN breaches ON breaches.sector_id = s.id
    LEFT JOIN ewi ON ewi.sector_id = s.id
    LEFT JOIN assess ON assess.sector_id = s.id
    LEFT JOIN grp_agg ON grp_agg.sector_id = s.id
    LEFT JOIN acts ON acts.sector_id = s.id
  ),
  scored AS (
    SELECT b.*,
           (b.ratio_breaches + b.severe_ewi + b.adverse_assessments
            + b.group_risk_signals + b.open_actions) AS evidence_count,
           (b.ratio_breaches * 3 + b.severe_ewi * 4 + b.adverse_assessments * 5
            + b.group_risk_signals * 3 + b.open_actions * 2)::numeric AS weighted
    FROM base b
  )
  SELECT sc.sector_id,
         sc.sector_name,
         sc.entity_count,
         sc.ratio_breaches,
         sc.severe_ewi,
         sc.adverse_assessments,
         sc.group_risk_signals,
         sc.open_actions,
         sc.evidence_count,
         CASE WHEN sc.evidence_count = 0 THEN NULL
              ELSE round(sc.weighted / GREATEST(sc.entity_count, 1), 2) END AS score,
         CASE
           WHEN sc.evidence_count = 0 THEN 'INSUFFICIENT_DATA'
           WHEN sc.weighted / GREATEST(sc.entity_count, 1) >= 8 THEN 'CRITICAL'
           WHEN sc.weighted / GREATEST(sc.entity_count, 1) >= 4 THEN 'HIGH'
           WHEN sc.weighted / GREATEST(sc.entity_count, 1) >= 1.5 THEN 'MEDIUM'
           ELSE 'LOW'
         END AS band
  FROM scored sc
  ORDER BY (sc.evidence_count = 0), sc.weighted / GREATEST(sc.entity_count, 1) DESC, sc.sector_name;
END;
$function$
;

;

-- restored from before-0107/tg_pacr_finalised_guard.sql
CREATE OR REPLACE FUNCTION public.tg_pacr_finalised_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
DECLARE v_status text;
BEGIN
  SELECT status INTO v_status FROM public.prudential_assessments
   WHERE id = COALESCE(NEW.assessment_id, OLD.assessment_id);
  IF v_status IN ('approved','closed') THEN
    RAISE EXCEPTION 'component ratings of a finalised assessment are immutable';
  END IF;
  RETURN COALESCE(NEW, OLD);
END $function$
;

;

-- restored from before-0107/trg_prudential_assessments_content_write_guard.sql
CREATE OR REPLACE FUNCTION public.trg_prudential_assessments_content_write_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  IF current_user NOT IN ('authenticated', 'anon') THEN
    RETURN NEW;
  END IF;
  IF TG_OP = 'INSERT' THEN
    IF NEW.overall_rating IS NOT NULL
       OR COALESCE(NEW.ratings, '{}'::jsonb) <> '{}'::jsonb
       OR NEW.auto_suggested_rating IS NOT NULL
       OR NEW.override_reason IS NOT NULL
       OR COALESCE(NEW.evidence_refs, '[]'::jsonb) <> '[]'::jsonb
       OR COALESCE(NEW.signal_snapshot, '{}'::jsonb) <> '{}'::jsonb
       OR NEW.return_id IS NOT NULL
       OR NEW.return_filing_id IS NOT NULL
       OR NEW.return_filing_version_id IS NOT NULL
       OR NEW.reporting_period_id IS NOT NULL
       OR NEW.supervisory_assessment_id IS NOT NULL
       OR NEW.rationale IS NOT NULL
       OR NEW.conclusion IS NOT NULL
       OR NEW.recommended_response IS NOT NULL
       OR NEW.review_notes IS NOT NULL THEN
      RAISE EXCEPTION 'prudential_assessment_content_via_routine_only' USING ERRCODE = '42501';
    END IF;
  ELSE
    IF NEW.overall_rating IS DISTINCT FROM OLD.overall_rating
       OR NEW.ratings IS DISTINCT FROM OLD.ratings
       OR NEW.auto_suggested_rating IS DISTINCT FROM OLD.auto_suggested_rating
       OR NEW.override_reason IS DISTINCT FROM OLD.override_reason
       OR NEW.evidence_refs IS DISTINCT FROM OLD.evidence_refs
       OR NEW.signal_snapshot IS DISTINCT FROM OLD.signal_snapshot
       OR NEW.return_id IS DISTINCT FROM OLD.return_id
       OR NEW.return_filing_id IS DISTINCT FROM OLD.return_filing_id
       OR NEW.return_filing_version_id IS DISTINCT FROM OLD.return_filing_version_id
       OR NEW.reporting_period_id IS DISTINCT FROM OLD.reporting_period_id
       OR NEW.supervisory_assessment_id IS DISTINCT FROM OLD.supervisory_assessment_id
       OR NEW.entity_id IS DISTINCT FROM OLD.entity_id
       OR NEW.period_start IS DISTINCT FROM OLD.period_start
       OR NEW.period_end IS DISTINCT FROM OLD.period_end
       OR NEW.rationale IS DISTINCT FROM OLD.rationale
       OR NEW.conclusion IS DISTINCT FROM OLD.conclusion
       OR NEW.recommended_response IS DISTINCT FROM OLD.recommended_response
       OR NEW.review_notes IS DISTINCT FROM OLD.review_notes THEN
      RAISE EXCEPTION 'prudential_assessment_content_via_routine_only' USING ERRCODE = '42501';
    END IF;
  END IF;
  RETURN NEW;
END $function$
;

;

-- helpers and readers added by Fix 8 are dropped only after the routines that call them are restored
drop function if exists public.prudential_assessment_actor_role(uuid);
drop function if exists public.prudential_risk_of_record_history(uuid);
drop function if exists public.prudential_risk_of_record_current(uuid);
drop function if exists public.prudential_risk_of_record_publish(uuid);
drop function if exists public.prudential_assessment_filing_bind_check(uuid, uuid);
drop function if exists public.prudential_assessment_snapshot_diff(jsonb, jsonb);
drop function if exists public.prudential_assessment_signal_snapshot_build(uuid, uuid);
drop function if exists public.prudential_assessment_is_author(uuid, uuid);
drop function if exists public.prudential_assessment_contributor_record(uuid);

commit;
