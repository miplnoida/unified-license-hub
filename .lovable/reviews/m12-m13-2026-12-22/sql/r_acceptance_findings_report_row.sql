-- Draft-only test row for the findings report regression (2026-12-22): one historical-format
-- examination finding on the existing closed Meridian review EXM-2026-00002. Not seed data.
INSERT INTO public.examination_findings (id, examination_id, reference, title, category, severity, status, target_date, created_by)
SELECT 'a1213000-0000-4000-8000-000000000018', e.id, 'EXM-2026-00002-F01', 'Liquidity return reconciliation not evidenced', 'Liquidity', 'medium', 'closed', DATE '2027-01-29',
       (SELECT id FROM public.profiles WHERE email='m1213-ex2@qa.olras.invalid')
  FROM public.examinations e WHERE e.reference='EXM-2026-00002'
ON CONFLICT (id) DO NOTHING;
