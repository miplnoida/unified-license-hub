-- A listed responsibility whose every sector, sub-sector or institution has ended no longer attaches the person to that regulator.
-- Home regulators, 'all sectors' responsibilities and AML/CFT responsibilities keep today's rule.
CREATE FUNCTION public.staff_portfolio_attaches(_portfolio uuid, _coverage_mode text, _function uuid) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
 SELECT COALESCE(_coverage_mode,'all')<>'listed'
  OR EXISTS(SELECT 1 FROM public.staff_portfolio_scopes c WHERE c.portfolio_id=_portfolio AND c.ended_at IS NULL AND (c.effective_from IS NULL OR c.effective_from<=now()) AND (c.effective_to IS NULL OR c.effective_to>now()))
  OR EXISTS(SELECT 1 FROM public.regulatory_functions f WHERE f.id=_function AND f.module_key='aml_supervision')
$$;
REVOKE ALL ON FUNCTION public.staff_portfolio_attaches(uuid,text,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.staff_portfolio_attaches(uuid,text,uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.sec_user_regulators(_user_id uuid)
 RETURNS uuid[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(array_agg(DISTINCT s.x), '{}'::uuid[]) FROM (
    SELECT p.regulator_id AS x FROM public.profiles p WHERE p.id = _user_id AND p.regulator_id IS NOT NULL
    UNION
    SELECT sp.regulator_id FROM public.staff_portfolios sp
     WHERE sp.user_id = _user_id AND sp.regulator_id IS NOT NULL
       AND lower(COALESCE(sp.status, '')) = 'active'
       AND sp.effective_from <= now()
       AND (sp.effective_to IS NULL OR sp.effective_to > now()) AND public.staff_portfolio_attaches(sp.id,sp.coverage_mode,sp.regulatory_function_id)
  ) s;
$function$;

CREATE OR REPLACE FUNCTION public.staff_application_regulators(_user uuid, _area text DEFAULT 'licensing'::text)
 RETURNS uuid[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 SELECT COALESCE(array_agg(DISTINCT x.r),'{}'::uuid[]) FROM (
  SELECT p.regulator_id r FROM public.profiles p WHERE p.id=_user AND p.regulator_id IS NOT NULL
  UNION SELECT sp.regulator_id FROM public.staff_portfolios sp LEFT JOIN public.regulatory_functions f ON f.id=sp.regulatory_function_id
   WHERE sp.user_id=_user AND sp.regulator_id IS NOT NULL AND sp.status='active' AND sp.effective_from<=now() AND (sp.effective_to IS NULL OR sp.effective_to>now()) AND public.staff_portfolio_attaches(sp.id,sp.coverage_mode,sp.regulatory_function_id)
     AND (_area='finance' OR sp.regulatory_function_id IS NULL OR f.module_key='license_management' OR (_area='fit_and_proper' AND f.module_key='fit_and_proper'))
  UNION SELECT v.value_id FROM public.sec_user_roles ur JOIN public.sec_roles ro ON ro.id=ur.role_id AND COALESCE(ro.status,'active')='active'
    JOIN public.sec_role_scopes rs ON rs.role_id=ro.id JOIN public.sec_modules m ON m.id=rs.module_id JOIN public.sec_scope_types st ON st.id=rs.scope_type_id AND st.key='regulator'
    JOIN public.sec_role_scope_values v ON v.role_scope_id=rs.id AND v.value_id IS NOT NULL
   WHERE ur.user_id=_user AND COALESCE(ur.status,'active')='active' AND (ur.effective_from IS NULL OR ur.effective_from<=now()) AND (ur.effective_until IS NULL OR ur.effective_until>=now())
     AND m.key=CASE _area WHEN 'finance' THEN 'fee_management' WHEN 'fit_and_proper' THEN 'fit_and_proper' ELSE 'application_management' END
 ) x $function$;

CREATE OR REPLACE FUNCTION public.module_staff_regulators(_user uuid, _modules text[])
 RETURNS uuid[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 SELECT COALESCE(array_agg(DISTINCT x.r),'{}'::uuid[]) FROM (
  SELECT p.regulator_id r FROM public.profiles p WHERE p.id=_user AND p.regulator_id IS NOT NULL
  UNION SELECT sp.regulator_id FROM public.staff_portfolios sp LEFT JOIN public.regulatory_functions f ON f.id=sp.regulatory_function_id
   WHERE sp.user_id=_user AND sp.regulator_id IS NOT NULL AND sp.status='active' AND sp.effective_from<=now() AND (sp.effective_to IS NULL OR sp.effective_to>now()) AND public.staff_portfolio_attaches(sp.id,sp.coverage_mode,sp.regulatory_function_id)
     AND (sp.regulatory_function_id IS NULL OR f.module_key=ANY(_modules))
  UNION SELECT v.value_id FROM public.sec_user_roles ur JOIN public.sec_roles ro ON ro.id=ur.role_id AND COALESCE(ro.status,'active')='active'
    JOIN public.sec_role_scopes rs ON rs.role_id=ro.id JOIN public.sec_modules m ON m.id=rs.module_id JOIN public.sec_scope_types st ON st.id=rs.scope_type_id AND st.key='regulator'
    JOIN public.sec_role_scope_values v ON v.role_scope_id=rs.id AND v.value_id IS NOT NULL
   WHERE ur.user_id=_user AND COALESCE(ur.status,'active')='active' AND (ur.effective_from IS NULL OR ur.effective_from<=now()) AND (ur.effective_until IS NULL OR ur.effective_until>=now())
     AND (m.key=ANY(_modules) OR m.key='supervisory_spine')
 ) x $function$;

CREATE OR REPLACE FUNCTION public.notification_regulator_permission_holders(_regulator_id uuid, _module text, _action text)
 RETURNS TABLE(user_id uuid, basis text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH attached AS (
    SELECT p.id
      FROM public.profiles p
     WHERE _regulator_id IS NOT NULL
       AND lower(COALESCE(p.status, 'active')) = 'active'
       AND public.is_internal_staff(p.id)
       AND (p.regulator_id = _regulator_id
            OR EXISTS (SELECT 1 FROM public.staff_portfolios sp
                        WHERE sp.user_id = p.id AND sp.regulator_id = _regulator_id
                          AND lower(COALESCE(sp.status, '')) = 'active'
                          AND sp.effective_from <= now()
                          AND (sp.effective_to IS NULL OR sp.effective_to > now()) AND public.staff_portfolio_attaches(sp.id,sp.coverage_mode,sp.regulatory_function_id)))
  ), holders AS (
    SELECT a.id FROM attached a WHERE public.has_permission(a.id, _module, _action)
  ), admins AS (
    SELECT p.id
      FROM public.profiles p
     WHERE _regulator_id IS NOT NULL
       AND p.regulator_id = _regulator_id
       AND lower(COALESCE(p.status, 'active')) = 'active'
       AND p.id IN (SELECT public.notification_recipients_for_role('admin'))
  )
  SELECT h.id, 'permission_holder'::text FROM holders h
  UNION ALL
  SELECT ad.id, 'regulator_admin_fallback'::text FROM admins ad
   WHERE NOT EXISTS (SELECT 1 FROM holders);
$function$;
