-- Rollback for 0160 + 0161 (institution change proposals with evidence).
-- Run only after the Propose a change form has been removed from the screens.
-- Applied proposals stay applied; this removes the proposal command, the evidence list and its file rules.
DROP POLICY IF EXISTS "entity change evidence upload" ON storage.objects;
DROP POLICY IF EXISTS "entity change evidence read" ON storage.objects;
DROP FUNCTION IF EXISTS public.entity_change_propose(uuid, text, jsonb, text, jsonb, date, uuid);
DROP FUNCTION IF EXISTS public.entity_change_set_review_info(uuid);
DROP FUNCTION IF EXISTS public.entity_structure_registered_address(uuid);
DROP FUNCTION IF EXISTS public.entity_change_evidence_can_read(uuid);
DROP FUNCTION IF EXISTS public.entity_change_can_propose(uuid);
DROP TABLE IF EXISTS public.entity_change_set_evidence;
-- Restore the previous read rule on institution facts.
ALTER POLICY "entity facts readable" ON public.entity_facts
  USING (public.has_permission(auth.uid(), 'entity_structure', 'view')
         OR public.has_permission(auth.uid(), 'licensee_management', 'view')
         OR public.wb_entity_member(entity_id));
-- apply_entity_change_set and entity_change_set_transition: restore their bodies from the
-- definitions in force before 0160 (transition: migration that last defined it before 0160;
-- apply: the same body as in 0160 without the named-owner and conflict block). After that:
-- DROP FUNCTION public.entity_change_resolve_owner_party(uuid, jsonb, boolean);
-- DROP FUNCTION public.ownership_change_conflicts(uuid, uuid, numeric, numeric, uuid);
-- DROP FUNCTION public.ownership_upstream_parties(uuid);
-- The private file store "entity-change-evidence" and its files are kept; remove them separately if required.
