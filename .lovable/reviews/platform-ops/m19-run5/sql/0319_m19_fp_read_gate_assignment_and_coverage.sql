-- Module 19 (DEF-E3-279): gate stays a necessary condition of the existing rules.
CREATE OR REPLACE FUNCTION public.fp_caller_reads_any(_user uuid)
 RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
BEGIN
  IF _user IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;
  -- own record, or a record this person created or submitted
  IF EXISTS (SELECT 1 FROM public.fp_individuals fi WHERE fi.user_id = _user OR fi.created_by = _user) THEN RETURN true; END IF;
  IF EXISTS (SELECT 1 FROM public.fp_assessments a WHERE a.submitted_by = _user OR a.created_by = _user) THEN RETURN true; END IF;
  -- staff read only records of a regulator they cover (fp_row_in_scope)
  IF public.fp_is_staff(_user) AND cardinality(public.sec_user_regulators(_user)) = 0 THEN RETURN false; END IF;
  IF public.has_permission(_user, 'fit_and_proper', 'view_all_entities')
     OR public.has_permission(_user, 'fit_and_proper', 'edit')
     OR public.has_permission(_user, 'fit_and_proper', 'workflow_action') THEN
    RETURN true;
  END IF;
  IF NOT public.has_permission(_user, 'fit_and_proper', 'view') THEN RETURN false; END IF;
  -- view only: needs an institution assignment (any function, any date: a superset of
  -- user_has_entity_assignment) on an institution that has a Fit & Proper record
  RETURN EXISTS (
    SELECT 1 FROM (
      SELECT a.entity_id AS id FROM public.entity_supervision_assignments a
       WHERE a.lead_supervisor_user_id = _user OR a.alternate_supervisor_user_id = _user OR a.supervisor_id = _user
      UNION
      SELECT l.id FROM public.licensees l
       WHERE l.lead_regulator_id = _user OR l.regulator_officer_id = _user OR l.alternate_regulator_id = _user
    ) e
    WHERE EXISTS (SELECT 1 FROM public.fp_individual_roles r WHERE r.licensee_id = e.id)
       OR EXISTS (SELECT 1 FROM public.fp_assessments fa WHERE fa.licensee_id = e.id)
  );
END;
$function$;