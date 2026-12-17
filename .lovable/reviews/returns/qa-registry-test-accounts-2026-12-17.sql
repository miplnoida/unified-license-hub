-- Owner decision 2026-12-17 12:25 UTC: "Mark test accounts as test".
-- Registers the certification Filing User and System Administrator as test identities so that
-- notifications their activity raises are stamped QA-origin and external email is withheld.
INSERT INTO public.qa_identity_registry (user_id, matched_email, source) VALUES
 ('f7f97c1d-e172-461c-87e0-b6d5ebb61195', 'licensee_secondary_user@mishainfotech.com', 'owner_decision_2026_12_17'),
 ('cbce55aa-4310-4dc9-a4e1-dcf1bc71b5e9', 'system_administrator@mishainfotech.com', 'owner_decision_2026_12_17');

-- Rollback:
-- DELETE FROM public.qa_identity_registry
--  WHERE source = 'owner_decision_2026_12_17'
--    AND user_id IN ('f7f97c1d-e172-461c-87e0-b6d5ebb61195','cbce55aa-4310-4dc9-a4e1-dcf1bc71b5e9');
