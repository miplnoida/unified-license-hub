-- EV-E4-39 isolated run. A Finance verifier holding only "Verify payments" cannot see any payment
-- (defect D-ISO-09): the Payments screen reads the payments list directly and the read rule admits only
-- the payer, Admin and Super Admin. To let the separate Finance person verify through the normal screen,
-- the Finance QA account is given the legacy Admin level. Granted by the setup Super Administrator.
BEGIN;
INSERT INTO public.user_roles (user_id, role) VALUES ('75248d50-2b98-494e-b777-7b4a1f7f70b1','admin') ON CONFLICT DO NOTHING;
UPDATE public.profiles SET role='admin' WHERE id='75248d50-2b98-494e-b777-7b4a1f7f70b1';
COMMIT;
