-- A closed or cancelled prudential examination is read-only for its team, scope, information requests, work papers, findings, exit meeting and reports.
CREATE OR REPLACE FUNCTION public.examination_child_write_allowed(_uid uuid, _examination_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT NOT public.examination_is_prudential(_examination_id)
      OR (NOT EXISTS (SELECT 1 FROM public.examinations x WHERE x.id = _examination_id AND x.stage IN ('closed','cancelled'))
          AND (public.is_super_admin(_uid)
               OR ((public.examination_action_allowed(_uid, _examination_id, 'edit', false)
                    OR public.examination_action_allowed(_uid, _examination_id, 'workflow_action', false))
                   AND EXISTS (SELECT 1 FROM public.examinations e
                                WHERE e.id = _examination_id
                                  AND public.can_read_examination(_uid, e.entity_id)
                                  AND public.supervisory_entity_scope_permits(_uid, e.entity_id)))));
$function$;
