-- Complaint triage details are read only inside the triage commands.
REVOKE ALL ON FUNCTION public.complaint_triage_inputs(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.complaint_triage_inputs(uuid) TO service_role;
