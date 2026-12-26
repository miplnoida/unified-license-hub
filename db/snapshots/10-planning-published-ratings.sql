-- Invented published ratings so the planning and examination journeys (T12-01, T12-04, T13-02) can start.
-- Applied by hand after 07. Prerequisite only: the plans, changes and teams themselves are made on screen.
INSERT INTO public.prudential_assessments (id, entity_id, period_start, period_end, overall_rating, status, rationale, conclusion, recommended_response,
  no_filing_relied_on, no_filing_reason, created_by, reviewed_by, approved_by, submitted_at, reviewed_at, approved_at)
SELECT x.id, x.ent, '2026-01-01', '2026-12-31', x.rating, 'approved', x.why, 'Condition consistent with the component ratings.', 'Include in the 2027 supervisory plan.',
  true, 'Rated from the on-site review completed in November 2026.', e.id, s.id, t.id, '2026-12-01T09:00:00Z', '2026-12-02T09:00:00Z', '2026-12-03T09:00:00Z'
FROM (VALUES
  ('00000000-0000-4000-8000-000000001701'::uuid,'00000000-0000-4000-8000-0000000014b1'::uuid,'4 - Marginal','Capital buffers narrowed and arrears rose during the year.'),
  ('00000000-0000-4000-8000-000000001702','00000000-0000-4000-8000-0000000014b2','2 - Satisfactory','Capital and liquidity remained comfortably above the minimum.')) x(id,ent,rating,why),
  auth.users e, auth.users s, auth.users t
WHERE e.email='m1415-examiner@qa.olras.invalid' AND s.email='m1415-supervisor@qa.olras.invalid' AND t.email='m1415-supervisor2@qa.olras.invalid'
ON CONFLICT (id) DO NOTHING;
SELECT public.prudential_risk_of_record_publish(id) FROM public.prudential_assessments WHERE id IN ('00000000-0000-4000-8000-000000001701','00000000-0000-4000-8000-000000001702');
