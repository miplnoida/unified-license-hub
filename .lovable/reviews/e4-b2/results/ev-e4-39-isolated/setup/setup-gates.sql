-- EV-E4-39 isolated run: no admin screen exists for licensing_gate_configs (defect D-ISO-08).
-- Declares, for the Co-operatives Supervision Division only, that an application fee is payable
-- and that fit & proper does not apply to this licence type.
BEGIN;
INSERT INTO public.licensing_gate_configs (gate_key, applicability, regulator_id, notes, created_by)
VALUES
 ('fees','REQUIRED','22ac9416-074c-458d-a837-40e26a6c9384','Application fee is payable for co-operative licences','a6b7cad6-faae-4f47-bfea-58b324641c41'),
 ('fit_and_proper','NOT_APPLICABLE','22ac9416-074c-458d-a837-40e26a6c9384','Fit and proper assessment is not part of the co-operative licence application','a6b7cad6-faae-4f47-bfea-58b324641c41');
COMMIT;
