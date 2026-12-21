CREATE OR REPLACE FUNCTION public.entity_change_evidence_can_read(_entity_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT auth.uid() IS NOT NULL AND public.entity_structure_can_view(_entity_id);
$$;
REVOKE ALL ON FUNCTION public.entity_change_evidence_can_read(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.entity_change_evidence_can_read(uuid) TO authenticated, service_role;

ALTER POLICY "entity change evidence read" ON storage.objects
  USING (bucket_id = 'entity-change-evidence'
         AND public.entity_change_evidence_can_read(((storage.foldername(name))[1])::uuid));

-- Served only through entity_change_set_review_info, like the other structural tables.
DROP POLICY "change set evidence readable" ON public.entity_change_set_evidence;
REVOKE SELECT ON public.entity_change_set_evidence FROM authenticated;