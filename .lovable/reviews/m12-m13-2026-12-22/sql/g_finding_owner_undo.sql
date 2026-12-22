DROP TRIGGER IF EXISTS trg_supervisory_finding_owner_guard ON public.supervisory_finding;
DROP FUNCTION IF EXISTS public.supervisory_finding_owner_guard();
DROP FUNCTION IF EXISTS public.supervisory_finding_owner_candidates(uuid);
DROP FUNCTION IF EXISTS public.supervisory_finding_owner_eligible(uuid, uuid);
