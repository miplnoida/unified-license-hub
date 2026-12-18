-- Owner authorisation 2026-12-18 02:29 UTC: "Register all applicable test identities internally and verify
-- email suppression before starting." Hidden marker only (qa_identity_registry is service-role only).
-- 1) Emerald Isle applicant (Mary Ryan).  2) Every synthetic "Certification - ..." persona not yet registered,
--    so that staff steps taken by these personas raise test-origin notices (external email withheld).
INSERT INTO public.qa_identity_registry (user_id, matched_email, source)
SELECT p.id, p.email, 'owner_decision_2026_12_18_emerald_isle'
  FROM public.profiles p
 WHERE (p.id = '52c46387-1b4e-4414-a30a-2d684406580d'
        OR (p.full_name LIKE 'Certification - %' AND p.email LIKE '%@mishainfotech.com'))
   AND NOT EXISTS (SELECT 1 FROM public.qa_identity_registry q WHERE q.user_id = p.id);

-- Rollback (removes only the rows added here; the two rows from 2026-12-17 stay):
-- DELETE FROM public.qa_identity_registry WHERE source = 'owner_decision_2026_12_18_emerald_isle';

-- Read-back after the first statement: 44 Certification personas added; Mary Ryan was not matched because the
-- applicant lives in pre_license_users (no profile row). Added explicitly:
INSERT INTO public.qa_identity_registry (user_id, matched_email, source)
VALUES ('52c46387-1b4e-4414-a30a-2d684406580d', 'mary.ryan@yopmail.com', 'owner_decision_2026_12_18_emerald_isle');
-- Covered by the same rollback (source filter).
