-- Rollback of S16b: live rule text captured 2 Dec 2026 10:44 UTC.
ALTER POLICY "license_certificates holder read" ON storage.objects USING (((bucket_id = 'license-certificates'::text) AND (EXISTS ( SELECT 1
   FROM ((licenses l
     JOIN licensees lic ON ((lic.license_id = l.id)))
     JOIN entity_user_access eua ON ((eua.entity_id = lic.id)))
  WHERE (((l.id)::text = split_part(objects.name, '/'::text, 1)) AND (eua.user_id = auth.uid()) AND (eua.is_active = true))))));
