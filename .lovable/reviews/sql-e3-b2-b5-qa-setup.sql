-- E3 QA-only setup (owner approved 2026-12-01 12:52 IST). No standard role or existing record changed.
-- B2: QA Approver as lead prudential supervisor of the QA institution (QA-E3 Registration Applicant Ltd).
INSERT INTO public.entity_supervision_assignments
  (id, entity_id, supervisor_id, lead_supervisor_user_id, supervisor_name, status, effective_from,
   regulator_id, regulatory_function_id, assignment_reason, is_primary)
VALUES ('e3b20000-0000-4000-8000-000000000001', 'c25f633d-2b01-4e80-9b7d-0aa5a48c6402',
   '6350bd7b-1948-4b04-b116-6bf7848eb9e3', '6350bd7b-1948-4b04-b116-6bf7848eb9e3', 'QA E1 Approver', 'active', now(),
   '7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece', '37d4bb93-6407-4ff9-83b0-d8c4a43c604a',
   'QA certification E3 - temporary, owner-approved B2 (1 Dec 2026). Remove at cleanup.', true);

-- B5: two temporary document roles (maker / checker), 8 + 7 = 15 permission entries, 12 distinct keys.
INSERT INTO public.sec_roles (id, key, name, description, role_type, role_category, dashboard_tier, status, is_system, is_break_glass)
VALUES
 ('e3b50000-0000-4000-8000-000000000001','qa_document_maker','QA Document Maker (temporary)','QA certification E3 only - upload and prepare documents. Remove at cleanup.','internal','custom','operational','active',false,false),
 ('e3b50000-0000-4000-8000-000000000002','qa_document_checker','QA Document Checker (temporary)','QA certification E3 only - verify and accept documents. Remove at cleanup.','internal','custom','operational','active',false,false);

INSERT INTO public.sec_role_permissions (role_id, permission_id)
SELECT v.role_id::uuid, sp.id
FROM (VALUES
 ('e3b50000-0000-4000-8000-000000000001','view'),('e3b50000-0000-4000-8000-000000000001','view_entity'),
 ('e3b50000-0000-4000-8000-000000000001','upload'),('e3b50000-0000-4000-8000-000000000001','download'),
 ('e3b50000-0000-4000-8000-000000000001','create_version'),('e3b50000-0000-4000-8000-000000000001','edit_metadata'),
 ('e3b50000-0000-4000-8000-000000000001','classify'),('e3b50000-0000-4000-8000-000000000001','link_record'),
 ('e3b50000-0000-4000-8000-000000000002','view'),('e3b50000-0000-4000-8000-000000000002','view_entity'),
 ('e3b50000-0000-4000-8000-000000000002','download'),('e3b50000-0000-4000-8000-000000000002','verify'),
 ('e3b50000-0000-4000-8000-000000000002','accept'),('e3b50000-0000-4000-8000-000000000002','reject'),
 ('e3b50000-0000-4000-8000-000000000002','audit_view')
) AS v(role_id, perm_key)
JOIN public.sec_modules m ON m.key = 'document_management'
JOIN public.sec_permissions sp ON sp.module_id = m.id AND sp.key = v.perm_key;

INSERT INTO public.sec_user_roles (user_id, role_id, status, effective_from) VALUES
 ('c4164d3b-2cd0-4d46-9a72-489d3cb879f6','e3b50000-0000-4000-8000-000000000001','active',now()),
 ('6350bd7b-1948-4b04-b116-6bf7848eb9e3','e3b50000-0000-4000-8000-000000000002','active',now());

-- B2 extension, 1 Dec 2026 08:20 UTC: QA Officer assigned to the QA institution for the on-site examination function
-- (inspector role grant is "assigned"-scoped). Row id e3b20000-0000-4000-8000-000000000002.
