-- Invented published rating for Vieux Fort Credit Union Ltd so one institution has a licence, returns, a case and a risk rating (T03-06).
-- Applied by hand after 13. The case itself is opened on screen.
INSERT INTO public.prudential_assessments (id, entity_id, period_start, period_end, overall_rating, status, rationale, conclusion, recommended_response,
  no_filing_relied_on, no_filing_reason, created_by, reviewed_by, approved_by, submitted_at, reviewed_at, approved_at)
SELECT '00000000-0000-4000-8000-000000001703','00000000-0000-4000-8000-0000000014b3','2026-01-01','2026-12-31','3 - Fair','approved','Liquidity narrowed in the third quarter and recovered by year end.',
  'Condition consistent with the component ratings.','Monitor quarterly.',true,'Rated from the on-site review completed in November 2026.',e.id,s.id,t.id,'2026-12-01T09:00:00Z','2026-12-02T09:00:00Z','2026-12-03T09:00:00Z'
FROM auth.users e, auth.users s, auth.users t WHERE e.email='m1415-examiner@qa.olras.invalid' AND s.email='m1415-supervisor@qa.olras.invalid' AND t.email='m1415-supervisor2@qa.olras.invalid' ON CONFLICT (id) DO NOTHING;
SELECT public.prudential_risk_of_record_publish('00000000-0000-4000-8000-000000001703');
-- The practice licences were recorded with a holder only; the institution page reads the holder link.
INSERT INTO public.entity_licenses(entity_id,license_id,is_primary,source,effective_from)
SELECT l.holder_id,l.id,true,'LICENCE_ISSUANCE',l.valid_from FROM public.licenses l WHERE l.license_number IN ('LIC-2026-001401','LIC-2026-001402','LIC-2026-001403') AND NOT EXISTS(SELECT 1 FROM public.entity_licenses e WHERE e.license_id=l.id);
