-- Rollback for 0159_legal_name_change_updates_matching_display_name.sql
DROP TRIGGER IF EXISTS trg_organization_legal_name_display_projection ON public.organizations;
DROP FUNCTION IF EXISTS public.organization_legal_name_display_projection();

UPDATE public.organizations
   SET display_name = 'QA-E3 Registration Applicant Ltd'
 WHERE party_id = 'c8534d0a-f00e-47c8-8f90-54fac3696a9f'
   AND legal_name = 'QA-E3 Registration Applicant Limited'
   AND display_name = 'QA-E3 Registration Applicant Limited';

UPDATE public.parties
   SET display_name = 'QA-E3 Registration Applicant Ltd'
 WHERE id = 'c8534d0a-f00e-47c8-8f90-54fac3696a9f'
   AND display_name = 'QA-E3 Registration Applicant Limited';
