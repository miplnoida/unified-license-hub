-- Module 17 (T17-05): the stored file of a registered document version can never be removed by its
-- uploader or anyone else; before, an uploader could delete the file behind a registered document.
-- Other stored files keep the earlier rule (protected when on hold, disposed or accepted as evidence).
CREATE OR REPLACE FUNCTION public.dms_storage_path_protected(_name text)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT EXISTS (SELECT 1 FROM public.document_versions v
                   JOIN public.document_groups g ON g.id = v.group_id
                  WHERE v.storage_path = _name
                    AND (split_part(_name, '/', 2) = 'dms-ingest'
                         OR g.legal_hold_status = 'on_hold' OR g.disposition_status = 'disposed'
                         OR g.acceptance_status IN ('accepted','conditionally_accepted')));
$function$;
