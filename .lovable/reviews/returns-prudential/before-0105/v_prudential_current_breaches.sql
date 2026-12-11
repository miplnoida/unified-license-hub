CREATE OR REPLACE VIEW public.v_prudential_current_breaches WITH (security_invoker=on) AS
 SELECT b.id,
    b.return_id,
    b.return_config_id,
    b.metric_key,
    b.level,
    b.value,
    b.threshold_value,
    b.comparator,
    b.detected_at,
    b.notified,
    b.risk_level,
    b.threshold_version,
    COALESCE(b.acknowledged_at, ack.acknowledged_at) AS acknowledged_at,
    COALESCE(b.acknowledged_by, ack.acknowledged_by) AS acknowledged_by,
    COALESCE(b.acknowledgement_note, ack.note) AS acknowledgement_note,
    b.escalated_enforcement_id,
    b.escalated_at,
    b.escalated_by,
    b.entity_id,
    b.return_filing_id,
    b.return_filing_version_id,
    b.reporting_period_id,
    b.regulatory_metric_id,
    b.detection_source,
    b.detection_run_id,
    b.evidence,
    rp.period_label,
    rp.period_end,
    f.filing_reference,
    f.status AS filing_status,
    ack.id AS acknowledgement_id,
    ack.acknowledged_by AS acknowledged_by_user,
    ack.acknowledged_at AS acknowledged_at_ts,
    ack.note AS acknowledgement_note_text
   FROM (((return_threshold_breaches b
     JOIN return_filings f ON ((f.id = b.return_filing_id)))
     LEFT JOIN reporting_periods rp ON ((rp.id = b.reporting_period_id)))
     LEFT JOIN LATERAL ( SELECT a.id,
            a.acknowledged_by,
            a.acknowledged_at,
            a.note
           FROM return_threshold_breach_acknowledgements a
          WHERE (a.breach_id = b.id)
          ORDER BY a.acknowledged_at DESC NULLS LAST
         LIMIT 1) ack ON (true))
  WHERE ((b.detection_source = 'CANONICAL_ENGINE'::text) AND (COALESCE(f.status, ''::text) <> 'WITHDRAWN'::text) AND (b.detection_run_id = ( SELECT r.id
           FROM prudential_detection_runs r
          WHERE (r.return_filing_version_id = b.return_filing_version_id)
          ORDER BY r.started_at DESC NULLS LAST
         LIMIT 1)));
