-- Temporary M10-M11 records for the supervisory-action access check (this draft only; not example data).
INSERT INTO public.prudential_actions (id, entity_id, source_type, action_type, title, description, severity, due_date, status, completion_notes, waiver_reason, cancellation_reason, action_reference, evidence_required, created_by)
SELECT v.id::uuid, v.entity_id::uuid, 'manual', v.action_type, v.title, v.description, 'medium', date '2027-01-29', v.status, v.completion_notes, NULL, v.cancellation_reason, v.ref, v.evidence_required,
       (SELECT id FROM public.profiles WHERE email='demo@example.com')
FROM (VALUES
 ('a1100000-0000-4000-8000-000000000001','52112b8b-0f01-4682-a5c7-fc316797dfd8','remediation','Strengthen liquidity contingency funding plan','Submit the board-approved contingency funding plan with updated stress assumptions.','open','Supervisor working note: management commitment judged weak; consider escalation if the plan is late.',NULL,'SA-M1011-001',true),
 ('a1100000-0000-4000-8000-000000000002','52112b8b-0f01-4682-a5c7-fc316797dfd8','remediation','Review of related-party exposure limits','Withdrawn before issue.','cancelled',NULL,'Superseded by the examination finding; not issued to the institution.','SA-M1011-002',false),
 ('a1100000-0000-4000-8000-000000000003','52112b8b-0f01-4682-a5c7-fc316797dfd8','monitoring','Enhanced monitoring of deposit concentration','Internal monitoring of the twenty largest depositors.','open','Internal: watch-list candidate.',NULL,'SA-M1011-003',false),
 ('a1100000-0000-4000-8000-000000000004','bec47e13-f3d4-42ff-aafc-eef2462a24dc','remediation','Update credit risk grading policy','Submit the revised credit risk grading policy.','open',NULL,NULL,'SA-M1011-004',false)
) AS v(id, entity_id, action_type, title, description, status, completion_notes, cancellation_reason, ref, evidence_required)
ON CONFLICT (id) DO NOTHING;
