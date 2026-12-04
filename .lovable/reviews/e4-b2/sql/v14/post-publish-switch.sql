-- NOT APPLIED. Run only after the updated screens are published (the published screens still
-- request signed links and would stop opening files).
-- Purpose: nobody can mint a storage link that outlives a revoked permission, even by calling
-- the storage service directly. Reads stay governed by the existing per-bucket rules.
-- Unverified: the operation names below follow the storage service's naming; confirm with one
-- signed-in QA request (expected: opening a file works, requesting a link is refused).
CREATE POLICY "no_signed_links_for_private_files" ON storage.objects
  AS RESTRICTIVE FOR SELECT TO authenticated
  USING (
    bucket_id IN ('avatars', 'branding-assets')
    OR coalesce(storage.operation(), '') NOT IN ('storage.object.sign', 'storage.object.sign_many')
  );

-- Rollback (restores link creation; reads unchanged):
-- DROP POLICY "no_signed_links_for_private_files" ON storage.objects;
