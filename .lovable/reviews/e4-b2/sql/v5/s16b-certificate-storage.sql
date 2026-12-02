-- S16b PROPOSED, NOT APPLIED. Licence-certificate file rule: the holder's link must be current
-- (active, started, not ended), the same rule S16 uses everywhere else. Staff rule unchanged.
ALTER POLICY "license_certificates holder read" ON storage.objects USING (((bucket_id = 'license-certificates'::text) AND (EXISTS ( SELECT 1
   FROM ((licenses l
     JOIN licensees lic ON ((lic.license_id = l.id)))
     JOIN entity_user_access eua ON ((eua.entity_id = lic.id)))
  WHERE (((l.id)::text = split_part(objects.name, '/'::text, 1)) AND (eua.user_id = auth.uid()) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date))))));
