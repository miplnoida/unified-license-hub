-- Undo for 0227 and 0228 (prudential findings and corrective actions limited to institution responsibility). Draft reference only.
DROP POLICY IF EXISTS supervisory_finding_entity_scope_read ON public.supervisory_finding;
DROP POLICY IF EXISTS supervisory_remediation_entity_scope_read ON public.supervisory_remediation_action;
DROP FUNCTION IF EXISTS public.supervisory_finding_entity_scope_allows(uuid, uuid, text);
