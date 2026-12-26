CREATE OR REPLACE FUNCTION public.examination_action_allowed(_user_id uuid, _examination_id uuid, _action text, _require_case_team boolean DEFAULT true)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_entity uuid; v_aml boolean; v_domain text;
BEGIN
  IF _user_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user_id) THEN RETURN true; END IF;
  IF NOT public.can_act_on_examination(_user_id, _action) THEN RETURN false; END IF;

  SELECT entity_id, upper(COALESCE(domain_code,'PRUDENTIAL')) INTO v_entity, v_domain FROM public.examinations WHERE id=_examination_id;
  v_aml := v_domain IN ('AML_CFT','AML');
  IF v_entity IS NOT NULL
     AND NOT (CASE WHEN v_aml
           THEN public.regulatory_scope_allows_unbounded(_user_id,'inspection_management',_action,NULL,NULL,NULL,v_entity,NULL,NULL)
           ELSE public.regulatory_scope_allows(_user_id,'inspection_management',_action,NULL,NULL,NULL,v_entity,NULL) END)
     -- A prudential examination may be led by prudential staff (examination_lead_eligible offers them):
     -- the same scope test in their own module, and only for the team of this examination.
     AND NOT (v_domain = 'PRUDENTIAL'
           AND public.examination_case_team_role(_user_id,_examination_id) IS NOT NULL
           AND public.user_has_entity_assignment(_user_id, v_entity)
           AND public.regulatory_scope_allows(_user_id,'prudential_supervision',_action,NULL,NULL,NULL,v_entity,NULL)) THEN
    RETURN false;
  END IF;

  IF _require_case_team
     AND public.examination_case_team_role(_user_id,_examination_id) IS NULL THEN
    RETURN false;
  END IF;
  RETURN true;
END; $function$;