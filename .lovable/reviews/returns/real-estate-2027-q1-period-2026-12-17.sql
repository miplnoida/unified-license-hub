-- Owner decision 2026-12-17 12:24 UTC: "Open 2027-Q1 early" for the Real Estate institution
-- (entity e83deb62-2345-448b-96cb-a9f6c306e6c7, obligation 5b87565a-d38a-4fa1-8183-9aa52b0fbbca,
-- REAL_ESTATE_DEVELOPER_QTR, due 90 days after period end).
-- Mirrors returns_generate_periods_internal values; the admin Generate button only reaches today's date.
-- The obligation row itself is not changed (next_due_date left as stored).
INSERT INTO public.reporting_periods
  (entity_reporting_obligation_id, period_label, period_start, period_end, due_date, status, opened_at)
VALUES ('5b87565a-d38a-4fa1-8183-9aa52b0fbbca', '2027-Q1', DATE '2027-01-01', DATE '2027-03-31',
        DATE '2027-06-29', 'SCHEDULED', NULL)
ON CONFLICT (entity_reporting_obligation_id, period_start, period_end) DO NOTHING;

-- Rollback (only while no filing uses the period):
-- DELETE FROM public.reporting_periods p
--  WHERE p.entity_reporting_obligation_id = '5b87565a-d38a-4fa1-8183-9aa52b0fbbca'
--    AND p.period_label = '2027-Q1'
--    AND NOT EXISTS (SELECT 1 FROM public.return_filings f WHERE f.reporting_period_id = p.id);
