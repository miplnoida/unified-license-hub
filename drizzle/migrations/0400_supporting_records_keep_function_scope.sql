CREATE OR REPLACE FUNCTION public.correspondence_record_in_scope(_user uuid,_type text,_source uuid,_entity uuid,_regulator uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT _user IS NOT NULL AND (public.is_super_admin(_user) OR CASE
 WHEN lower(COALESCE(_type,'')) LIKE 'aml%' THEN CASE WHEN _entity IS NOT NULL THEN public.institution_in_scope(_user,_entity,'case') WHEN _regulator IS NOT NULL THEN _regulator=ANY(public.institution_staff_regulators(_user)) ELSE false END
 WHEN lower(COALESCE(_type,'')) LIKE 'correspondence%' THEN false
 WHEN lower(COALESCE(_type,'')) IN ('application','applications') AND _source IS NOT NULL THEN EXISTS(SELECT 1 FROM public.applications ap WHERE ap.id=_source) AND public.application_within_responsibility(_user,_source)
 WHEN _source IS NOT NULL AND NULLIF(_type,'') IS NOT NULL THEN public.staff_record_in_scope(_user,_type,_source::text)
 WHEN _entity IS NOT NULL THEN public.module_entity_in_scope(_user,_entity,ARRAY['correspondence_management'])
 WHEN _regulator IS NOT NULL THEN _regulator=ANY(public.sec_user_regulators(_user,ARRAY['correspondence_management']))
 ELSE false END);
$$;
REVOKE ALL ON FUNCTION public.correspondence_record_in_scope(uuid,text,uuid,uuid,uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.correspondence_record_in_scope(uuid,text,uuid,uuid,uuid) TO service_role;
CREATE OR REPLACE FUNCTION public.correspondence_staff_thread_ids(_user uuid)
RETURNS uuid[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT COALESCE(array_agg(t.id),'{}'::uuid[]) FROM public.correspondence_threads t
 WHERE public.correspondence_staff_in_scope(_user,t.id,true);
$$;
CREATE OR REPLACE FUNCTION public.tg_correspondence_scope_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
 IF auth.uid() IS NULL THEN RETURN NEW; END IF;
 IF TG_OP='INSERT' THEN
  IF public.is_internal_staff(auth.uid()) AND (NEW.licensee_id IS NOT NULL OR NEW.source_id IS NOT NULL OR NEW.regulator_id IS NOT NULL) AND NOT public.correspondence_record_in_scope(auth.uid(),NEW.source_type,NEW.source_id,NEW.licensee_id,NEW.regulator_id) THEN
   RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
  RETURN NEW;
 END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_in_scope(auth.uid(),OLD.id,true) THEN
  RAISE EXCEPTION 'This conversation belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_can_work(auth.uid(),OLD.id) THEN
  RAISE EXCEPTION 'Your access to conversations is read only.' USING ERRCODE='42501'; END IF;
 IF NEW.assigned_officer_id IS NOT NULL AND NEW.assigned_officer_id IS DISTINCT FROM OLD.assigned_officer_id
    AND NOT public.correspondence_staff_in_scope(NEW.assigned_officer_id,OLD.id,false) THEN
  RAISE EXCEPTION 'The chosen officer is not authorised for this institution. Choose an officer of its regulator.' USING ERRCODE='42501'; END IF;
 IF public.is_internal_staff(auth.uid()) AND (NEW.licensee_id IS DISTINCT FROM OLD.licensee_id OR NEW.source_id IS DISTINCT FROM OLD.source_id OR NEW.source_type IS DISTINCT FROM OLD.source_type OR NEW.regulator_id IS DISTINCT FROM OLD.regulator_id) AND NOT public.correspondence_record_in_scope(auth.uid(),NEW.source_type,NEW.source_id,NEW.licensee_id,NEW.regulator_id) THEN
  RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 RETURN NEW;
END $function$;
CREATE OR REPLACE FUNCTION public.e360_section_in_scope(_user uuid, _entity uuid, _section text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 SELECT public.e360_section_allowed(_user,_section) AND (_section LIKE 'aml%' OR CASE
   WHEN _section IN ('overview','identity','business_profile','licences','ownership','relationships','governance','timeline','provenance') THEN public.institution_in_scope(_user,_entity,'record')
   ELSE public.module_entity_in_scope(_user,_entity,ARRAY[CASE
      WHEN _section LIKE 'fit_and_proper%' THEN 'fit_and_proper' WHEN _section IN ('prudential','risk','supervision') THEN 'prudential_supervision'
      WHEN _section='returns' THEN 'returns_management' WHEN _section='examinations' THEN 'inspection_management'
      WHEN _section='enforcement' THEN 'enforcement_management' WHEN _section='market_conduct' THEN 'market_conduct' ELSE 'none' END]) END) $function$;
CREATE OR REPLACE FUNCTION public.dms_can_view_document(_group_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.document_groups g
     WHERE g.id = _group_id
       AND auth.uid() IS NOT NULL
       AND CASE
         -- A disposed document is closed to everyone; only records staff see that it existed.
         WHEN g.disposition_status = 'disposed'
           THEN public.is_super_admin(auth.uid()) OR public.dms_has('manage_retention')
         ELSE
           public.is_super_admin(auth.uid())
           OR g.owner_id = auth.uid()
           OR (public.is_doc_staff(auth.uid())
               AND public.document_staff_right(auth.uid(), COALESCE(NULLIF(g.entity_type,''), CASE WHEN g.primary_entity_id IS NOT NULL THEN 'institution' END), g.entity_id::text)
               AND (COALESCE(g.confidentiality_classification,'entity') IN ('public','entity')
                    OR (g.confidentiality_classification = 'regulator_internal' AND public.dms_has('view_internal'))
                    OR (g.confidentiality_classification IN ('restricted','confidential','legal_privileged')
                        AND public.dms_has('view_restricted')))
               -- Institution scope: inside the officer's institutions, or (no institution yet / whole
               -- register) only with the document right meant for that.
               AND CASE
                     WHEN g.primary_entity_id IS NOT NULL THEN public.can_read_licensee(auth.uid(), g.primary_entity_id)
                       AND (lower(COALESCE(g.source_module,'')) LIKE 'aml%' OR CASE WHEN NULLIF(g.entity_type,'') IS NOT NULL AND lower(g.entity_type) NOT IN ('institution','entity','licensee') AND g.entity_id IS NOT NULL THEN public.staff_record_in_scope(auth.uid(),g.entity_type,g.entity_id::text) WHEN NULLIF(g.source_module,'') IS NOT NULL AND g.source_module<>'document_management' THEN public.module_entity_in_scope(auth.uid(),g.primary_entity_id,ARRAY[g.source_module]) ELSE public.institution_in_scope(auth.uid(),g.primary_entity_id,'case') END)
                     -- No institution recorded: the record the document is filed on decides; an unknown record opens nothing.
                     WHEN NULLIF(btrim(COALESCE(g.entity_id::text,'')),'') IS NOT NULL THEN public.staff_record_in_scope(auth.uid(), g.entity_type, g.entity_id::text)
                     ELSE public.dms_has('view') OR public.dms_has('bulk_manage') END)
           OR (g.primary_entity_id IS NOT NULL
               AND NOT public.is_doc_staff(auth.uid())
               AND COALESCE(g.confidentiality_classification,'entity') IN ('public','entity')
               AND public.can_current_user_access_licensee(g.primary_entity_id, NULL))
       END);
$function$;
