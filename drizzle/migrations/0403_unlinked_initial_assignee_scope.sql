CREATE OR REPLACE FUNCTION public.tg_correspondence_scope_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN

 IF TG_OP='INSERT' THEN
   IF lower(COALESCE(NEW.source_type,'')) LIKE 'aml%' OR public.activity_entry_is_aml(NEW.source_type,NEW.source_id::text) THEN

 IF auth.uid() IS NULL THEN RETURN NEW; END IF;
 IF TG_OP='INSERT' THEN
  IF NEW.licensee_id IS NOT NULL AND public.is_internal_staff(auth.uid()) AND NOT public.institution_in_scope(auth.uid(),NEW.licensee_id,'case') THEN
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
 IF NEW.licensee_id IS NOT NULL AND NEW.licensee_id IS DISTINCT FROM OLD.licensee_id AND public.is_internal_staff(auth.uid())
    AND NOT public.institution_in_scope(auth.uid(),NEW.licensee_id,'case') THEN
  RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 RETURN NEW;

   END IF;
 ELSE
   IF lower(COALESCE(NEW.source_type,'')) LIKE 'aml%' OR public.activity_entry_is_aml(NEW.source_type,NEW.source_id::text) THEN

 IF auth.uid() IS NULL THEN RETURN NEW; END IF;
 IF TG_OP='INSERT' THEN
  IF NEW.licensee_id IS NOT NULL AND public.is_internal_staff(auth.uid()) AND NOT public.institution_in_scope(auth.uid(),NEW.licensee_id,'case') THEN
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
 IF NEW.licensee_id IS NOT NULL AND NEW.licensee_id IS DISTINCT FROM OLD.licensee_id AND public.is_internal_staff(auth.uid())
    AND NOT public.institution_in_scope(auth.uid(),NEW.licensee_id,'case') THEN
  RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 RETURN NEW;

   END IF;
 END IF;
 IF auth.uid() IS NULL THEN RETURN NEW; END IF;
 IF TG_OP='INSERT' THEN
  IF NEW.assigned_officer_id IS NOT NULL AND NOT (CASE WHEN NEW.licensee_id IS NULL AND NEW.source_id IS NULL AND NEW.regulator_id IS NULL THEN COALESCE(public.sec_user_regulators(NEW.created_by,ARRAY['correspondence_management']) && public.sec_user_regulators(NEW.assigned_officer_id,ARRAY['correspondence_management']),false) ELSE public.correspondence_record_in_scope(NEW.assigned_officer_id,NEW.source_type,NEW.source_id,NEW.licensee_id,NEW.regulator_id) END) THEN
   RAISE EXCEPTION 'The chosen officer is not authorised for this record.' USING ERRCODE='42501'; END IF;
  IF public.is_internal_staff(auth.uid()) AND (NEW.licensee_id IS NOT NULL OR NEW.source_id IS NOT NULL OR NEW.regulator_id IS NOT NULL) AND NOT public.correspondence_record_in_scope(auth.uid(),NEW.source_type,NEW.source_id,NEW.licensee_id,NEW.regulator_id) THEN
   RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
  RETURN NEW;
 END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_in_scope(auth.uid(),OLD.id,true) THEN
  RAISE EXCEPTION 'This conversation belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_can_work(auth.uid(),OLD.id) THEN
  RAISE EXCEPTION 'Your access to conversations is read only.' USING ERRCODE='42501'; END IF;
 IF NEW.assigned_officer_id IS NOT NULL AND (NEW.assigned_officer_id IS DISTINCT FROM OLD.assigned_officer_id OR NEW.licensee_id IS DISTINCT FROM OLD.licensee_id OR NEW.source_id IS DISTINCT FROM OLD.source_id OR NEW.source_type IS DISTINCT FROM OLD.source_type OR NEW.regulator_id IS DISTINCT FROM OLD.regulator_id) AND NOT (CASE WHEN NEW.licensee_id IS NULL AND NEW.source_id IS NULL AND NEW.regulator_id IS NULL THEN COALESCE(public.sec_user_regulators(NEW.created_by,ARRAY['correspondence_management']) && public.sec_user_regulators(NEW.assigned_officer_id,ARRAY['correspondence_management']),false) ELSE public.correspondence_record_in_scope(NEW.assigned_officer_id,NEW.source_type,NEW.source_id,NEW.licensee_id,NEW.regulator_id) END) THEN
  RAISE EXCEPTION 'The chosen officer is not authorised for this institution. Choose an officer of its regulator.' USING ERRCODE='42501'; END IF;
 IF public.is_internal_staff(auth.uid()) AND (NEW.licensee_id IS DISTINCT FROM OLD.licensee_id OR NEW.source_id IS DISTINCT FROM OLD.source_id OR NEW.source_type IS DISTINCT FROM OLD.source_type OR NEW.regulator_id IS DISTINCT FROM OLD.regulator_id) AND NOT public.correspondence_record_in_scope(auth.uid(),NEW.source_type,NEW.source_id,NEW.licensee_id,NEW.regulator_id) THEN
  RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 RETURN NEW;
END $function$;

