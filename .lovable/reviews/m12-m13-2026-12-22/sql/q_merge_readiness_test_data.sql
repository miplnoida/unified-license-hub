-- Draft-only (Modules 12-13 merge readiness, 2026-12-22). The update from the app emptied this
-- draft's data, so the examinations used for the final checks are placed directly as test data.
-- The actions being checked (sending a request, reading reports and findings) are then done on screen.
DO $$
DECLARE m uuid := (SELECT id FROM public.licensees WHERE name='Meridian Commercial Bank Limited');
        c uuid := (SELECT id FROM public.licensees WHERE name='Coral Harbour Bank Limited');
        u_ex2 uuid := (SELECT id FROM public.profiles WHERE email='m1213-ex2@qa.olras.invalid');
        u_ex1 uuid := (SELECT id FROM public.profiles WHERE email='m1213-ex1@qa.olras.invalid');
        u_is1 uuid := (SELECT id FROM public.profiles WHERE email='m1213-is1@qa.olras.invalid');
        u_ps1 uuid := (SELECT id FROM public.profiles WHERE email='m1213-ps1@qa.olras.invalid');
        a uuid; b uuid; d uuid; f uuid;
BEGIN
  IF EXISTS (SELECT 1 FROM public.examinations WHERE title LIKE 'Merge readiness%') THEN RETURN; END IF;
  INSERT INTO public.examinations (entity_id, title, examination_type, engagement_type, stage, domain_code, lead_examiner_id, created_by, origin_provenance, period_under_review_start, period_under_review_end)
  VALUES (m, 'Merge readiness - open off-site review', 'OFFSITE_REVIEW', 'OFFSITE_REVIEW', 'pre_exam_request', 'PRUDENTIAL', u_ex2, u_ps1, 'GOVERNED', '2026-01-01', '2026-12-31') RETURNING id INTO a;
  INSERT INTO public.examinations (entity_id, title, examination_type, engagement_type, stage, domain_code, lead_examiner_id, created_by, origin_provenance, period_under_review_start, period_under_review_end, closed_at, closed_by)
  VALUES (m, 'Merge readiness - closed off-site review', 'OFFSITE_REVIEW', 'OFFSITE_REVIEW', 'closed', 'PRUDENTIAL', u_ex2, u_ps1, 'GOVERNED', '2025-01-01', '2025-12-31', now(), u_ex2) RETURNING id INTO b;
  INSERT INTO public.examinations (entity_id, title, examination_type, engagement_type, stage, domain_code, lead_examiner_id, created_by, origin_provenance, period_under_review_start, period_under_review_end, closed_at, closed_by)
  VALUES (c, 'Merge readiness - closed targeted examination', 'OFFSITE_REVIEW', 'OFFSITE_REVIEW', 'closed', 'PRUDENTIAL', u_ex1, u_ps1, 'GOVERNED', '2025-01-01', '2025-12-31', now(), u_ex1) RETURNING id INTO d;
  INSERT INTO public.examination_team_members (examination_id, user_id, member_name, team_role, created_by)
  VALUES (a, u_ex2, 'Examiner Two', 'lead_examiner', u_ps1), (b, u_ex2, 'Examiner Two', 'lead_examiner', u_ps1), (d, u_ex1, 'Lead Examiner One', 'lead_examiner', u_ps1);
  INSERT INTO public.examination_data_requests (examination_id, item_no, reference, title, description, data_format, due_date, status, requested_by, requested_from)
  VALUES (a, 1, 'RFI-001', 'Liquidity returns reconciliation for 2026', 'Reconciliation of the quarterly liquidity returns to the general ledger for each quarter of 2026.', 'Excel or PDF', current_date + 21, 'draft', u_ex2, 'Chief Financial Officer');
  INSERT INTO public.examination_reports (examination_id, report_type, version, title, executive_summary, content, status, prepared_by, approved_by, approved_at, issued_at, management_response)
  VALUES (b, 'draft', 1, 'Draft report for management response', 'Draft summary for comment.', 'Draft report text circulated for management response.', 'issued', u_ex2, u_is1, now(), now(), 'Management accepts the observations.'),
         (b, 'final', 1, 'Final report - 2025 off-site review of Meridian', 'Liquidity reporting is broadly reliable; one reconciliation weakness requires correction.', 'Final report text issued to Meridian Commercial Bank Limited.', 'issued', u_ex2, u_is1, now(), now(), NULL),
         (b, 'final', 2, 'Final report - revision being prepared', 'Unissued revision summary.', 'Unissued revision text - regulator only.', 'draft', u_ex2, NULL, NULL, NULL, NULL),
         (d, 'final', 1, 'Final report - 2025 targeted examination of Coral Harbour', 'Credit classification is adequate.', 'Final report text issued to Coral Harbour Bank Limited.', 'issued', u_ex1, u_is1, now(), now(), NULL);
  INSERT INTO public.supervisory_finding (reference, entity_id, domain_code, title, observation, required_action, severity, confidentiality, status, source_kind, examination_id, created_by, owner_id, issued_by, issued_at, due_date)
  VALUES ('SF-PRU-2026-90001', m, 'PRUDENTIAL', 'Liquidity return not reconciled to the ledger', 'The Q3 2025 liquidity return could not be reconciled to the general ledger.', 'Reconcile each quarterly liquidity return before submission.', 'MEDIUM', 'STANDARD', 'ISSUED', 'OFFSITE_REVIEW', b, u_ex2, u_ps1, u_ps1, now(), current_date + 60)
  RETURNING id INTO f;
  INSERT INTO public.supervisory_remediation_action (reference, finding_id, entity_id, domain_code, description, status)
  VALUES ('RA-2026-90001', f, m, 'PRUDENTIAL', 'Introduce a documented quarterly reconciliation signed by the Chief Financial Officer.', 'OPEN');
  INSERT INTO public.supervisory_finding (reference, entity_id, domain_code, title, observation, severity, confidentiality, status, source_kind, examination_id, created_by, owner_id)
  VALUES ('SF-PRU-2026-90002', m, 'PRUDENTIAL', 'Confidential governance observation', 'Regulator-only observation about a board member.', 'HIGH', 'CONFIDENTIAL', 'DRAFT', 'OFFSITE_REVIEW', b, u_ps1, u_ps1);
END $$;
