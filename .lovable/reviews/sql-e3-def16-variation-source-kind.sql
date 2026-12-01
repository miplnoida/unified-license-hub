-- Approved by owner 2026-12-01 11:28 IST (E3 continuation plan)
ALTER TABLE public.license_lifecycle_matters
  DROP CONSTRAINT license_lifecycle_matters_source_kind_check,
  ADD CONSTRAINT license_lifecycle_matters_source_kind_check CHECK (
    source_kind IS NULL OR source_kind = ANY (ARRAY[
      'condition_breach','prudential_matter','examination_finding','conduct_matter',
      'enforcement_case','complaint','licensing_review','entity_request',
      'time_based_expiry','manual_referral','regulator_initiated']));
