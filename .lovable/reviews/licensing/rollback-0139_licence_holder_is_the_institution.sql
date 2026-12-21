-- Undo for DEF-E3-92 (migration 0139 and the holder correction of 2026-12-21).
-- 1. Stop recording the institution as holder at issuance.
DROP TRIGGER IF EXISTS trg_entity_licenses_holder_is_institution ON public.entity_licenses;
DROP FUNCTION IF EXISTS public.tg_entity_licenses_holder_is_institution();

-- 2. Put the applying account back as holder of the corrected licences.
--    The previous holder of each one is the applicant of its originating application.
UPDATE public.licenses l
   SET holder_id = a.applicant_id, updated_at = now()
  FROM public.applications a
 WHERE a.id = l.application_id
   AND l.license_number IN (
     'LIC-2026-000033','LIC-2026-000034','LIC-2026-000149','LIC-2026-000163',
     'LIC-2026-000164','LIC-2026-000165','LIC-2026-000167','LIC-2026-000168',
     'LIC-2026-000169','LIC-2026-000170','LIC-2026-000171','LIC-2026-000172');
