-- Approved by owner 2026-12-01 11:39 IST
ALTER TABLE public.license_lifecycle_matters
  DROP CONSTRAINT license_lifecycle_matters_stage_check,
  ADD CONSTRAINT license_lifecycle_matters_stage_check CHECK (
    stage = ANY (ARRAY['OPEN','NOTICE_OF_PROPOSED_ACTION','REPRESENTATION_WINDOW','EVIDENCE_REVIEW',
      'VERIFICATION','SURRENDER_REVIEW','EXPIRY_REVIEW','DECISION_READY','DECIDED','CLOSED','ASSESSMENT']));
