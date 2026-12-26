-- Staff responsibilities: one ended-responsibility rule per area of work, enforced at each area's own
-- boundary (records, operations, background functions). has_permission / sec_has_permission are unchanged.
-- AML/CFT is never closed by this rule.

CREATE OR REPLACE FUNCTION public.staff_module_function(_module text) RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
  SELECT f.id FROM public.regulatory_functions f
   WHERE f.status='active' AND f.key = CASE
     WHEN _module IN ('license_management','application_management','licensing') THEN 'licensing'
     WHEN _module IN ('registration_management','onboarding') THEN 'registration'
     WHEN _module = 'returns_management' THEN 'returns'
     WHEN _module = 'prudential_supervision' THEN 'prudential'
     WHEN _module IN ('market_conduct','market_conduct_investigation') THEN 'market_conduct'
     WHEN _module = 'complaint_management' THEN 'complaints'
     WHEN _module = 'inspection_management' THEN 'inspection'
     WHEN _module = 'enforcement_management' THEN 'enforcement'
     WHEN _module = 'fit_and_proper' OR _module LIKE 'fit\_and\_proper\_%' THEN 'fit_and_proper'
     WHEN _module = 'prudential_payment_systems' THEN 'payment_systems'
     WHEN _module = 'coordination' OR _module LIKE 'coordination\_%' THEN 'coordination'
     WHEN _module = 'aml_supervision' THEN 'aml_cft' END
   LIMIT 1;
$$;

-- A responsibility counts from the day it starts. One that is only planned, or was cancelled before it
-- started, leaves the person exactly as they were.
CREATE OR REPLACE FUNCTION public.staff_portfolio_started(p public.staff_portfolios) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
  SELECT p.effective_from<=now() AND p.effective_from<=COALESCE(p.effective_to,'infinity'::timestamptz)
     AND (p.coverage_mode='all'
          OR NOT EXISTS(SELECT 1 FROM public.staff_portfolio_scopes s WHERE s.portfolio_id=p.id)
          OR EXISTS(SELECT 1 FROM public.staff_portfolio_scopes s WHERE s.portfolio_id=p.id
                     AND COALESCE(s.effective_from,p.effective_from)<=now()
                     AND COALESCE(s.effective_from,p.effective_from)<=COALESCE(s.ended_at,'infinity'::timestamptz)));
$$;

CREATE OR REPLACE FUNCTION public.staff_function_ended(_user uuid,_function_id uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
  SELECT CASE
    WHEN _user IS NULL OR _function_id IS NULL THEN false
    WHEN NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user) THEN false
    WHEN _function_id=(SELECT id FROM public.regulatory_functions WHERE module_key='aml_supervision') THEN false
    WHEN public.is_super_admin(_user) THEN false
    ELSE EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=_function_id) AND public.staff_portfolio_started(p))
     AND NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user AND p.status='active' AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=_function_id)
           AND p.effective_from<=now() AND (p.effective_to IS NULL OR p.effective_to>now())
           AND (p.coverage_mode='all' OR EXISTS(SELECT 1 FROM public.staff_portfolio_scopes s WHERE s.portfolio_id=p.id AND s.ended_at IS NULL
                 AND COALESCE(s.effective_from,p.effective_from)<=now() AND (COALESCE(s.effective_to,p.effective_to) IS NULL OR COALESCE(s.effective_to,p.effective_to)>now()))))
  END;
$$;
CREATE OR REPLACE FUNCTION public.staff_module_ended(_user uuid,_module text) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
  SELECT CASE WHEN _user IS NULL OR NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user) THEN false
              ELSE public.staff_function_ended(_user,public.staff_module_function(_module)) END;
$$;

-- False only when the person's own right to these records comes from areas of work whose every
-- responsibility has ended. A right through another area (or AML/CFT) keeps them open.
CREATE OR REPLACE FUNCTION public.staff_modules_open_for(_user uuid,_modules text[]) RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public AS $$
DECLARE m text; held text[]; closed boolean:=false;
BEGIN
 IF _user IS NULL OR NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user) THEN RETURN true; END IF;
 IF public.is_super_admin(_user) OR NOT EXISTS(SELECT 1 FROM unnest(_modules) x WHERE public.staff_module_ended(_user,x)) THEN RETURN true; END IF;
 SELECT COALESCE(array_agg(DISTINCT up.module_key),'{}') INTO held FROM public.sec_user_permissions(_user) up;
 FOREACH m IN ARRAY _modules LOOP
  IF m='supervisory_spine' THEN CONTINUE; END IF;  -- shared supervision tools are not an area of work
  IF public.staff_module_ended(_user,m) THEN closed:=closed OR m=ANY(held) OR 'supervisory_spine'=ANY(held);
  ELSIF m=ANY(held) THEN RETURN true; END IF;
 END LOOP;
 RETURN NOT closed;
END $$;
CREATE OR REPLACE FUNCTION public.staff_modules_open(_modules text[]) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
  SELECT public.staff_modules_open_for(auth.uid(),_modules);
$$;
-- What the screens use to close an area of work: the caller's own ended areas only.
CREATE OR REPLACE FUNCTION public.my_ended_responsibility_modules() RETURNS text[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
  SELECT COALESCE(array_agg(m.key ORDER BY m.key),'{}') FROM public.sec_modules m WHERE auth.uid() IS NOT NULL AND public.staff_module_ended(auth.uid(),m.key);
$$;

-- Operations that belong to one area of work, checked once per request before they run.
CREATE TABLE public.staff_function_routine(routine text PRIMARY KEY, modules text[] NOT NULL CHECK (cardinality(modules)>0));
GRANT SELECT ON public.staff_function_routine TO service_role;
REVOKE ALL ON public.staff_function_routine FROM anon,authenticated;
ALTER TABLE public.staff_function_routine ENABLE ROW LEVEL SECURITY;
COMMENT ON TABLE public.staff_function_routine IS 'Client-callable operations and the areas of work they belong to; read only by staff_function_request_gate.';
CREATE OR REPLACE FUNCTION public.staff_function_request_gate(_path text) RETURNS void LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public AS $$
DECLARE mods text[];
BEGIN
 IF _path IS NULL OR left(_path,5)<>'/rpc/' OR auth.uid() IS NULL THEN RETURN; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=auth.uid()) THEN RETURN; END IF;
 SELECT r.modules INTO mods FROM public.staff_function_routine r WHERE r.routine=substr(_path,6);
 IF mods IS NOT NULL AND NOT public.staff_modules_open(mods) THEN
  RAISE EXCEPTION 'RESPONSIBILITY_ENDED: your responsibility for this area of work has ended. Ask an administrator to assign a new one.' USING ERRCODE='42501';
 END IF;
END $$;

-- Applications ------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.application_within_responsibility(_user uuid,_application_id uuid) RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public AS $$
DECLARE a public.applications; sec uuid; sub uuid; reg uuid; fn uuid; ent uuid;
BEGIN
 IF _user IS NULL THEN RETURN false; END IF;
 IF public.is_super_admin(_user) THEN RETURN true; END IF;
 IF NOT public.is_internal_staff(_user) OR public.has_external_role(_user) THEN RETURN true; END IF;
 SELECT * INTO a FROM public.applications WHERE id=_application_id;
 IF a.id IS NULL THEN RETURN false; END IF;
 IF a.applicant_id=_user THEN RETURN true; END IF;
 fn:=(SELECT id FROM public.regulatory_functions WHERE module_key='license_management' AND status='active');
 IF fn IS NULL THEN RETURN false; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=fn) AND public.staff_portfolio_started(p)) THEN RETURN true; END IF;
 SELECT COALESCE(public.safe_uuid(a.data->>'sector_id'),lic.sector_id,l.sector_id),COALESCE(public.safe_uuid(a.data->>'sub_sector_id'),lic.sub_sector_id,l.sub_sector_id),COALESCE(a.regulator_id,lic.regulator_id),COALESCE(a.entity_id,l.id) INTO sec,sub,reg,ent FROM public.applications x LEFT JOIN public.licenses lic ON lic.application_id=x.id LEFT JOIN public.licensees l ON l.id=public.entity_for_license(lic.id) WHERE x.id=a.id ORDER BY lic.created_at DESC NULLS LAST,lic.id LIMIT 1;
 IF reg IS NULL AND sec IS NOT NULL THEN SELECT regulator_id INTO reg FROM public.sectors WHERE id=sec; END IF;
 IF reg IS NULL THEN RETURN false; END IF;
 IF sec IS NULL AND NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user AND p.status='active' AND p.coverage_mode='all' AND p.effective_from<=now() AND (p.effective_to IS NULL OR p.effective_to>now()) AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=fn) AND p.regulator_id=reg) THEN RETURN false; END IF;
 RETURN public.staff_portfolio_allows(_user,reg,fn,sec,sub,ent);
END $$;
CREATE OR REPLACE FUNCTION public.application_read_all(_user uuid) RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public AS $$
BEGIN
  IF _user IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;
  IF EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=(SELECT id FROM public.regulatory_functions WHERE module_key='license_management')) AND public.staff_portfolio_started(p)) THEN RETURN false; END IF;
  IF public.has_permission(_user, 'application_management', 'view_all_entities') THEN RETURN true; END IF;
  RETURN public.has_permission(_user, 'application_management', 'view') AND NOT public.has_external_role(_user);
END $$;
-- For links that may or may not point at an application.
CREATE OR REPLACE FUNCTION public.application_link_within_responsibility(_user uuid,_id uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
  SELECT _id IS NULL OR NOT EXISTS(SELECT 1 FROM public.applications a WHERE a.id=_id) OR public.application_within_responsibility(_user,_id);
$$;
CREATE OR REPLACE FUNCTION public.application_file_within_responsibility(_user uuid,_name text) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
  SELECT CASE WHEN NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user) THEN true ELSE NOT EXISTS(
    SELECT 1 FROM (
      SELECT d.entity_id::text AS id FROM public.documents d WHERE d.file_path=_name AND lower(COALESCE(d.entity_type,'')) IN ('application','pre_application','post_application','pre_license_application','post_license_application','form_submission')
      UNION ALL SELECT f.entity_id::text FROM public.file_uploads f WHERE f.file_path=_name AND lower(COALESCE(f.entity_type,'')) IN ('application','pre_application','post_application','pre_license_application','post_license_application','form_submission')
      UNION ALL SELECT split_part(_name,'/',2) WHERE split_part(_name,'/',1)='applications'
    ) x WHERE NOT public.application_link_within_responsibility(_user,public.safe_uuid(x.id))) END;
$$;
CREATE OR REPLACE FUNCTION public.application_responsibility_require(_application_id uuid) RETURNS void LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public AS $$
BEGIN
 IF auth.uid() IS NOT NULL AND NOT public.application_link_within_responsibility(auth.uid(),_application_id) THEN
  RAISE EXCEPTION 'Application is outside your responsibility.' USING ERRCODE='42501';
 END IF;
END $$;
-- Every change to an application or its case records, whichever operation makes it.
CREATE OR REPLACE FUNCTION public.application_responsibility_write_guard() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE r jsonb:=CASE WHEN TG_OP='INSERT' THEN to_jsonb(NEW) ELSE to_jsonb(OLD) END;
BEGIN
 IF auth.uid() IS NOT NULL AND EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=auth.uid()) THEN
  PERFORM public.application_responsibility_require(CASE WHEN TG_TABLE_NAME='applications' THEN r->>'id' ELSE r->>'application_id' END::uuid);
 END IF;
 IF TG_OP='DELETE' THEN RETURN OLD; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER aa_staff_responsibility_guard BEFORE UPDATE OR DELETE ON public.applications FOR EACH ROW EXECUTE FUNCTION public.application_responsibility_write_guard();
CREATE TRIGGER aa_staff_responsibility_guard BEFORE INSERT OR UPDATE OR DELETE ON public.application_rfis FOR EACH ROW EXECUTE FUNCTION public.application_responsibility_write_guard();
CREATE TRIGGER aa_staff_responsibility_guard BEFORE INSERT OR UPDATE OR DELETE ON public.sufficiency_determinations FOR EACH ROW EXECUTE FUNCTION public.application_responsibility_write_guard();
CREATE TRIGGER aa_staff_responsibility_guard BEFORE INSERT OR UPDATE OR DELETE ON public.approval_actions FOR EACH ROW EXECUTE FUNCTION public.application_responsibility_write_guard();
CREATE TRIGGER aa_staff_responsibility_guard BEFORE INSERT OR UPDATE OR DELETE ON public.application_legal_notes FOR EACH ROW EXECUTE FUNCTION public.application_responsibility_write_guard();
CREATE TRIGGER aa_staff_responsibility_guard BEFORE INSERT OR UPDATE OR DELETE ON public.application_legal_referrals FOR EACH ROW EXECUTE FUNCTION public.application_responsibility_write_guard();
CREATE TRIGGER aa_staff_responsibility_guard BEFORE INSERT OR UPDATE OR DELETE ON public.application_fp_links FOR EACH ROW EXECUTE FUNCTION public.application_responsibility_write_guard();
CREATE TRIGGER aa_staff_responsibility_guard BEFORE INSERT OR UPDATE OR DELETE ON public.application_form_requirements FOR EACH ROW EXECUTE FUNCTION public.application_responsibility_write_guard();
CREATE TRIGGER aa_staff_responsibility_guard BEFORE INSERT OR UPDATE OR DELETE ON public.application_ai_assessments FOR EACH ROW EXECUTE FUNCTION public.application_responsibility_write_guard();

-- Who may be given a piece of work: only someone whose current responsibility covers it.
CREATE OR REPLACE FUNCTION public.staff_work_item_assignee_ok(_user uuid,_work_type text,_domain text,_source_id uuid,_entity_id uuid) RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public AS $$
DECLARE mods text[]; m text; sc jsonb; fn uuid;
BEGIN
 IF upper(COALESCE(_domain,'')) IN ('AML_CFT','AML') OR public.is_super_admin(_user) THEN RETURN true; END IF;
 IF _work_type='APPLICATION_ASSESSMENT' THEN RETURN public.application_within_responsibility(_user,_source_id); END IF;
 mods:=CASE WHEN _work_type LIKE 'COMPLAINT%' THEN ARRAY['complaint_management'] WHEN _work_type LIKE 'ENFORCEMENT%' THEN ARRAY['enforcement_management']
   WHEN upper(COALESCE(_domain,'')) IN ('CONDUCT','MARKET_CONDUCT') THEN ARRAY['market_conduct']
   WHEN upper(COALESCE(_domain,''))='PRUDENTIAL' AND _work_type LIKE 'EXAMINATION%' THEN ARRAY['inspection_management','prudential_supervision']
   WHEN upper(COALESCE(_domain,''))='PRUDENTIAL' THEN ARRAY['prudential_supervision','inspection_management'] END;
 IF mods IS NULL THEN RETURN true; END IF;
 IF _entity_id IS NOT NULL THEN sc:=public.entity_regulatory_scope(_entity_id); END IF;
 FOREACH m IN ARRAY mods LOOP
  IF NOT EXISTS(SELECT 1 FROM public.sec_user_permissions(_user) up WHERE up.module_key=m) AND cardinality(mods)>1 THEN CONTINUE; END IF;
  fn:=public.staff_module_function(m);
  IF NOT public.staff_function_ended(_user,fn) AND (_entity_id IS NULL OR public.staff_portfolio_allows(_user,NULLIF(sc->>'regulator_id','')::uuid,fn,NULLIF(sc->>'sector_id','')::uuid,NULLIF(sc->>'sub_sector_id','')::uuid,_entity_id)) THEN RETURN true; END IF;
 END LOOP;
 -- nobody's area applies through a permission: only the ended rule matters
 RETURN cardinality(mods)>1 AND NOT EXISTS(SELECT 1 FROM public.sec_user_permissions(_user) up WHERE up.module_key=ANY(mods));
END $$;

REVOKE ALL ON FUNCTION public.staff_module_function(text),public.staff_portfolio_started(public.staff_portfolios),public.staff_function_ended(uuid,uuid),public.staff_module_ended(uuid,text),public.staff_modules_open_for(uuid,text[]),public.staff_function_request_gate(text),public.application_responsibility_require(uuid),public.application_responsibility_write_guard(),public.staff_work_item_assignee_ok(uuid,text,text,uuid,uuid),public.application_link_within_responsibility(uuid,uuid),public.application_file_within_responsibility(uuid,text) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.staff_modules_open(text[]),public.my_ended_responsibility_modules() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.staff_module_function(text),public.staff_portfolio_started(public.staff_portfolios),public.staff_function_ended(uuid,uuid),public.staff_module_ended(uuid,text),public.staff_modules_open_for(uuid,text[]),public.staff_function_request_gate(text),public.application_responsibility_require(uuid),public.application_responsibility_write_guard(),public.staff_work_item_assignee_ok(uuid,text,text,uuid,uuid),public.application_link_within_responsibility(uuid,uuid),public.application_file_within_responsibility(uuid,text) TO service_role;
GRANT EXECUTE ON FUNCTION public.staff_modules_open(text[]),public.my_ended_responsibility_modules() TO authenticated,service_role;
-- supervisory_work_item_assign runs with the caller's own rights and needs this answer.
GRANT EXECUTE ON FUNCTION public.staff_work_item_assignee_ok(uuid,text,text,uuid,uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.can_read_workflow_instance(_user uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.application_link_within_responsibility(_user,_entity_id) AND (public.is_super_admin(_user)
      OR public.has_permission(_user,'workflow_management','view')
      OR public.has_permission(_user,'workflow_management','view_all')
      OR public.can_view_any_workflow_entity(_user)
      OR public.is_workflow_step_participant(_user)
      OR EXISTS (SELECT 1 FROM public.applications a WHERE a.id=_entity_id AND a.applicant_id=_user)
      OR EXISTS (SELECT 1 FROM public.registrations r WHERE r.id=_entity_id AND r.user_id=_user));
$function$;

CREATE OR REPLACE FUNCTION public.can_view_application_legal_notes(_user_id uuid, _application_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_workflow_id uuid;
  v_step_id uuid;
BEGIN
  IF _user_id IS NULL OR _application_id IS NULL THEN
    RETURN false;
  END IF;
  IF NOT public.application_within_responsibility(_user_id,_application_id) THEN RETURN false; END IF;

  -- super_admin / admin / legal reviewers
  IF public.has_role(_user_id, 'super_admin'::app_role)
     OR public.has_role(_user_id, 'admin'::app_role)
     OR public.is_legal_compliance_user(_user_id) THEN
    RETURN true;
  END IF;

  -- Internal user who can act on any step of the application's workflow
  SELECT wi.workflow_id INTO v_workflow_id
  FROM public.workflow_instances wi
  WHERE wi.entity_type = 'application'
    AND wi.entity_id = _application_id
  ORDER BY wi.created_at DESC
  LIMIT 1;

  IF v_workflow_id IS NULL THEN
    RETURN false;
  END IF;

  FOR v_step_id IN
    SELECT id FROM public.approval_steps WHERE workflow_id = v_workflow_id
  LOOP
    BEGIN
      IF ((public.user_can_act_on_workflow_step(_user_id, v_step_id))->>'can_act')::boolean THEN
        RETURN true;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      -- ignore evaluation errors, keep checking
      NULL;
    END;
  END LOOP;

  RETURN false;
END;
$function$;

CREATE OR REPLACE FUNCTION public.can_access_review_entity(_user_id uuid, _entity_type text, _entity_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _step uuid;
  _ok boolean;
BEGIN
  IF _user_id IS NULL OR _entity_id IS NULL THEN
    RETURN false;
  END IF;

  IF _entity_type = 'application' AND NOT public.application_within_responsibility(_user_id,_entity_id) THEN
    RETURN false;
  END IF;

  IF public.is_collab_admin(_user_id) THEN
    RETURN true;
  END IF;

  IF _entity_type = 'application' THEN
    SELECT true INTO _ok FROM public.applications WHERE id = _entity_id AND applicant_id = _user_id;
    IF _ok THEN RETURN true; END IF;
  ELSIF _entity_type = 'registration' THEN
    SELECT true INTO _ok FROM public.registrations WHERE id = _entity_id AND user_id = _user_id;
    IF _ok THEN RETURN true; END IF;
  ELSIF _entity_type = 'complaint' THEN
    SELECT true INTO _ok FROM public.complaints WHERE id = _entity_id AND complainant_id = _user_id;
    IF _ok THEN RETURN true; END IF;
  ELSIF _entity_type = 'return' THEN
    SELECT true INTO _ok FROM public.returns_filed r
      WHERE r.id = _entity_id
        AND ((r.created_by = _user_id AND NOT public.has_external_role(_user_id))
             OR EXISTS (SELECT 1 FROM public.entity_user_access eua
                         WHERE (eua.entity_id = r.entity_id AND eua.user_id = _user_id) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)));
    IF _ok THEN RETURN true; END IF;
  END IF;

  SELECT ctx.step_id INTO _step
    FROM public.current_workflow_step_for(_entity_type, _entity_id) ctx
   LIMIT 1;

  IF _step IS NULL THEN
    RETURN false;
  END IF;

  SELECT true INTO _ok
    FROM public.review_step_permissions rsp
    JOIN public.user_dynamic_roles udr ON udr.role_id = rsp.role_id
   WHERE rsp.step_id = _step
     AND udr.user_id = _user_id
     AND rsp.enabled = true
     AND rsp.can_view = true
   LIMIT 1;

  RETURN COALESCE(_ok, false);
END;
$function$;

CREATE OR REPLACE FUNCTION public.can_view_communications(_object_type text, _object_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_licensee uuid;
  v_ok boolean := false;
BEGIN
  IF _object_id IS NULL OR v_uid IS NULL THEN
    RETURN false;
  END IF;

  IF public.is_super_admin(v_uid) THEN
    RETURN true;
  END IF;

  IF lower(COALESCE(_object_type, '')) = 'application' AND NOT public.application_within_responsibility(v_uid,_object_id) THEN
    RETURN false;
  END IF;

  v_licensee := public.user_licensee_id(v_uid);

  CASE lower(COALESCE(_object_type, ''))
    WHEN 'application' THEN
      SELECT EXISTS (
        SELECT 1 FROM public.applications a
         WHERE a.id = _object_id
           AND (
             a.applicant_id = v_uid
             OR (v_licensee IS NOT NULL
                 AND a.id IN (SELECT public.application_ids_for_licensee(v_licensee)))
             OR public.has_permission(v_uid, 'licensing', 'view')
           )
      ) INTO v_ok;

    WHEN 'complaint' THEN
      SELECT EXISTS (
        SELECT 1 FROM public.complaints c
         WHERE c.id = _object_id
           AND (
             c.internal_created_by = v_uid
             OR (v_licensee IS NOT NULL AND c.licensee_id = v_licensee)
             OR public.has_complaint_perm(v_uid, 'view_all')
             OR public.has_complaint_perm(v_uid, 'triage')
           )
      ) INTO v_ok;

    WHEN 'fp_assessment' THEN
      SELECT EXISTS (
        SELECT 1 FROM public.fp_assessments f
         WHERE f.id = _object_id
           AND (public.has_permission(v_uid, 'fit_and_proper', 'view')
                OR public.has_permission(v_uid, 'licensing', 'view')
                OR (v_licensee IS NOT NULL AND f.licensee_id = v_licensee))
      ) INTO v_ok;

    WHEN 'prudential_action' THEN
      SELECT EXISTS (
        SELECT 1 FROM public.prudential_actions p
         WHERE p.id = _object_id
           AND public.has_permission(v_uid, 'prudential_supervision', 'view')
      ) INTO v_ok;

    WHEN 'conduct_investigation' THEN
      SELECT EXISTS (
        SELECT 1 FROM public.conduct_investigations i
         WHERE i.id = _object_id
           AND public.has_permission(v_uid, 'market_conduct', 'view')
      ) INTO v_ok;

    WHEN 'enforcement_action' THEN
      SELECT EXISTS (
        SELECT 1 FROM public.enforcement_actions e
         WHERE e.id = _object_id
           AND public.has_permission(v_uid, 'market_conduct', 'view')
      ) INTO v_ok;

    ELSE
      v_ok := false;
  END CASE;

  RETURN COALESCE(v_ok, false);
END $function$;

CREATE OR REPLACE FUNCTION public.fee_can_view_application_finance(_uid uuid, _application_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _uid IS NOT NULL AND (
    (public.is_internal_staff_user(_uid) AND (_application_id IS NULL OR public.application_within_responsibility(_uid,_application_id)))
    OR EXISTS (SELECT 1 FROM public.applications a
                WHERE a.id = _application_id AND a.applicant_id = _uid)
    OR public.external_can_access_application(_uid, _application_id, 'view')
  );
$function$;

CREATE OR REPLACE FUNCTION public.correspondence_thread_visible(_thread_id uuid, _user_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.correspondence_threads t
    WHERE t.id = _thread_id
      AND (
        (public.is_internal_staff(_user_id) AND (lower(COALESCE(t.source_type,'')) NOT IN ('application','applications') OR t.source_id IS NULL OR public.application_link_within_responsibility(_user_id,t.source_id)))
        OR (
          t.is_entity_facing = true
          AND (
            EXISTS (
              SELECT 1 FROM public.applications a
              WHERE a.id = t.source_id
                AND t.source_type = 'application'
                AND a.applicant_id = _user_id
            )
            OR (
              NOT EXISTS (
                SELECT 1 FROM public.pre_license_users u
                WHERE u.id = _user_id
                  AND public.user_licensee_id(_user_id) IS NULL
              )
              AND (
                (t.licensee_id IS NOT NULL AND t.licensee_id = public.user_licensee_id(_user_id))
                OR t.created_by = _user_id
              )
            )
          )
        )
      )
  );
$function$;

CREATE OR REPLACE FUNCTION public.user_can_access_document_object(_object_name text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  rec record;
BEGIN
  IF uid IS NULL THEN
    RETURN false;
  END IF;

  IF public.is_internal_staff(uid) THEN
    RETURN public.application_file_within_responsibility(uid,_object_name);
  END IF;

  SELECT uploaded_by, entity_type, entity_id::text AS entity_id
    INTO rec
    FROM public.documents
   WHERE file_path = _object_name
   LIMIT 1;

  IF NOT FOUND THEN
    SELECT uploaded_by, entity_type, entity_id::text AS entity_id
      INTO rec
      FROM public.file_uploads
     WHERE file_path = _object_name
     LIMIT 1;
  END IF;

  IF NOT FOUND THEN
    RETURN false;
  END IF;

  IF rec.uploaded_by = uid THEN
    RETURN true;
  END IF;

  IF rec.entity_type = 'application' AND rec.entity_id IS NOT NULL THEN
    RETURN EXISTS (
      SELECT 1 FROM public.applications
      WHERE id::text = rec.entity_id AND applicant_id = uid
    );
  END IF;

  RETURN false;
END;
$function$;

CREATE OR REPLACE FUNCTION public.user_can_upload_document_object(_object_name text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  parts text[];
  top text;
  is_internal boolean;
  is_super boolean;
  v_entity_id uuid;
  v_entity_type text;
BEGIN
  IF uid IS NULL OR _object_name IS NULL OR length(_object_name) = 0 THEN
    RETURN false;
  END IF;

  parts := storage.foldername(_object_name);
  IF parts IS NULL OR array_length(parts, 1) IS NULL OR array_length(parts, 1) < 1 THEN
    -- Files at the bucket root are never allowed.
    RETURN false;
  END IF;

  top := parts[1];

  is_super := public.has_role(uid, 'super_admin'::app_role);
  is_internal := is_super
              OR public.has_role(uid, 'admin'::app_role)
              OR public.has_role(uid, 'supervisor'::app_role)
              OR public.has_role(uid, 'licensing_officer'::app_role)
              OR public.has_role(uid, 'analyst'::app_role);

  -- 1) Self folder: any authenticated user may upload under their own UID.
  --    Applicants are restricted to this branch only.
  IF top = uid::text THEN
    RETURN true;
  END IF;

  -- Beyond this point, only internal users can proceed.
  IF NOT is_internal THEN
    RETURN false;
  END IF;

  -- 2) applications/<application_id>/... — application must exist.
  IF top = 'applications' AND array_length(parts, 1) >= 2 THEN
    BEGIN
      v_entity_id := parts[2]::uuid;
    EXCEPTION WHEN OTHERS THEN
      RETURN false;
    END;
    RETURN EXISTS (SELECT 1 FROM public.applications WHERE id = v_entity_id) AND public.application_within_responsibility(uid,v_entity_id);
  END IF;

  -- 3) entities/<entity_type>/<entity_id>/... — known entity type + valid uuid.
  IF top = 'entities' AND array_length(parts, 1) >= 3 THEN
    v_entity_type := parts[2];
    BEGIN
      v_entity_id := parts[3]::uuid;
    EXCEPTION WHEN OTHERS THEN
      RETURN false;
    END;
    IF v_entity_type NOT IN ('application','license','licensee','complaint','return','inspection','enforcement') THEN
      RETURN false;
    END IF;
    RETURN true;
  END IF;

  -- 4) reviewers/<reviewer_uid>/... — only own folder, super-admin exempt.
  IF top = 'reviewers' AND array_length(parts, 1) >= 2 THEN
    BEGIN
      v_entity_id := parts[2]::uuid;
    EXCEPTION WHEN OTHERS THEN
      RETURN false;
    END;
    RETURN v_entity_id = uid OR is_super;
  END IF;

  -- Anything else is rejected.
  RETURN false;
END;
$function$;

CREATE OR REPLACE FUNCTION public.sec_secure_document_readable(_name text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE uid uuid := auth.uid(); top text; owner uuid; fu record; dv record; fs record;
BEGIN
  IF uid IS NULL OR _name IS NULL THEN RETURN false; END IF;
  IF public.dms_storage_path_disposed(_name) THEN RETURN false; END IF;  -- disposed: closed to everyone
  -- File check: a held-back file is closed to everyone; a file still waiting for its check (or whose
  -- check failed) can be read only by the person who uploaded it.
  SELECT f.scan_status, f.is_quarantined, f.uploaded_by INTO fs
    FROM public.file_uploads f WHERE f.file_path = _name ORDER BY f.created_at DESC LIMIT 1;
  IF FOUND THEN
    IF fs.is_quarantined OR fs.scan_status IN ('suspicious','infected','quarantined') THEN RETURN false; END IF;
    IF fs.scan_status NOT IN ('clean','legacy_unverified') AND fs.uploaded_by IS DISTINCT FROM uid THEN RETURN false; END IF;
  END IF;
  -- A registered document: released by its check, visible to the caller, and download right or owner.
  IF split_part(_name, '/', 2) = 'dms-ingest' THEN
    SELECT v.id, v.group_id, g.owner_id INTO dv
      FROM public.document_versions v JOIN public.document_groups g ON g.id = v.group_id
     WHERE v.storage_path = _name LIMIT 1;
    IF FOUND THEN
      RETURN public.dms_version_scan_clean(dv.id) AND public.dms_can_view_document(dv.group_id)
         AND (public.is_super_admin(uid) OR dv.owner_id = uid
              OR public.has_permission(uid, 'document_management', 'download'));
    END IF;
  END IF;
  top := split_part(_name, '/', 1);
  IF public.is_super_admin(uid) THEN RETURN true; END IF;
  IF top = uid::text THEN RETURN true; END IF;                 -- uploader
  IF NOT public.application_file_within_responsibility(uid,_name) THEN RETURN false; END IF;
  IF public.is_internal_staff(uid) THEN                        -- staff by module authority
    IF public.has_permission(uid,'licensee_management','view_all_entities')
        OR public.has_permission(uid,'audit_management','view')
        OR public.has_permission(uid,'application_management','view')
        OR public.has_permission(uid,'complaint_management','view')
        OR public.has_permission(uid,'returns_management','view') THEN
      RETURN true;
    END IF;
    -- Institution's answer to an examination information request: readable by staff who may read that examination.
    IF split_part(_name, '/', 3) = 'examination_data_request'
       AND split_part(_name, '/', 4) ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
      RETURN EXISTS (
        SELECT 1 FROM public.examination_data_requests r
        JOIN public.examinations e ON e.id = r.examination_id
        WHERE r.id = split_part(_name, '/', 4)::uuid
          AND public.can_read_examination_in_domain(uid, e.entity_id, e.domain_code));
    END IF;
    RETURN false;
  END IF;
  IF top = 'registrations' THEN RETURN false; END IF;          -- registrants: separate owner policy
  -- External: metadata authority first.
  SELECT entity_type, entity_id INTO fu FROM public.file_uploads WHERE file_path = _name LIMIT 1;
  IF FOUND AND fu.entity_type = 'application' AND fu.entity_id ~ '^[0-9a-f-]{36}$' THEN
    RETURN public.external_can_access_application(uid, fu.entity_id::uuid, 'can_view');
  END IF;
  -- External: same organisation as the uploader (canonical entity membership).
  IF top !~ '^[0-9a-f-]{36}$' THEN RETURN false; END IF;
  owner := top::uuid;
  RETURN EXISTS (SELECT 1 FROM public.external_user_entity_ids(uid) a
                 JOIN public.external_user_entity_ids(owner) b ON a = b);
END $function$;

CREATE OR REPLACE FUNCTION public.fp_application_link_allowed(_user uuid, _application_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.applications a
     WHERE a.id = _application_id
       AND COALESCE(a.status,'') NOT IN ('approved','rejected','draft','cancelled','withdrawn')
       AND public.application_within_responsibility(_user,a.id)
       AND (public.is_super_admin(_user)
            OR public.can_read_application(_user, a.id)
            OR (public.has_permission(_user,'fit_and_proper_initiation','initiate_assessment')
                AND a.regulator_id IS NOT NULL
                AND a.regulator_id = ANY (public.sec_user_regulators(_user)))));
$function$;

CREATE OR REPLACE FUNCTION public.license_related_cases(_license_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE uid uuid := auth.uid(); l record;
BEGIN
  IF uid IS NULL OR NOT public.is_internal_staff_user(uid) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE='42501'; END IF;
  SELECT * INTO l FROM public.licenses WHERE id = _license_id;
  IF l IS NULL THEN RAISE EXCEPTION 'LICENSE_NOT_FOUND' USING ERRCODE='22023'; END IF;

  RETURN jsonb_build_object(
    'originating_application', (
      SELECT jsonb_build_object('id', a.id, 'status', a.status, 'created_at', a.created_at,
                                'href', '/applications/' || a.id)
        FROM public.applications a WHERE a.id = l.application_id AND public.application_within_responsibility(uid,a.id)),
    'lifecycle_matters', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', m.id, 'matter_kind', m.matter_kind,
              'stage', m.stage, 'status', m.status, 'source_kind', m.source_kind,
              'created_at', m.created_at) ORDER BY m.created_at DESC), '[]'::jsonb)
        FROM public.license_lifecycle_matters m WHERE m.license_id = l.id),
    'conditions', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', c.id, 'status', c.status,
              'description', LEFT(COALESCE(c.description,''), 160)) ORDER BY c.created_at DESC), '[]'::jsonb)
        FROM public.license_conditions c WHERE c.license_id = l.id),
    'fp_roles', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', r.id, 'person_id', r.individual_id,
              'href', '/fpa/individuals/' || r.individual_id) ORDER BY r.created_at DESC), '[]'::jsonb)
        FROM public.fp_individual_roles r WHERE r.license_id = l.id),
    'fp_appeals', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', ap.id, 'status', ap.status) ORDER BY ap.created_at DESC), '[]'::jsonb)
        FROM public.fp_appeals ap WHERE ap.license_id = l.id),
    'supervisory_plans', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', sp.id, 'status', sp.status) ORDER BY sp.created_at DESC), '[]'::jsonb)
        FROM public.supervisory_plans sp WHERE sp.license_id = l.id),
    'enforcement', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', e.id, 'case_number', e.case_number,
              'status', e.status, 'href', '/enforcement/' || e.id) ORDER BY e.created_at DESC), '[]'::jsonb)
        FROM public.enforcement_actions e
       WHERE e.source_type = 'license' AND e.source_id = l.id),
    'decision_appeals', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', da.id, 'status', da.status) ORDER BY da.created_at DESC), '[]'::jsonb)
        FROM public.license_decision_appeals da
        JOIN public.license_decisions d ON d.id = da.decision_id
       WHERE d.license_id = l.id),
    'correspondence', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', t.id, 'subject', t.subject,
              'status', t.status, 'thread_type', t.thread_type, 'created_at', t.created_at,
              'href', '/correspondence/' || t.id) ORDER BY t.created_at DESC), '[]'::jsonb)
        FROM public.correspondence_threads t
       WHERE t.source_type = 'license' AND t.source_id = l.id));
END $function$;

CREATE OR REPLACE FUNCTION public.my_work_queue(_limit integer DEFAULT 25)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_lim integer := LEAST(GREATEST(coalesce(_limit,25), 1), 100);
  v_items jsonb := '[]'::jsonb;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('error','Not authenticated','code','UNAUTHORIZED');
  END IF;

  -- Provider identities only ever see their own scoped work packages.
  IF NOT public.is_internal_staff(v_uid) THEN
    IF NOT public.is_provider_member(v_uid) THEN
      RETURN jsonb_build_object('items','[]'::jsonb,'counts','{}'::jsonb,
        'context','none','read_model','my_work_queue','is_authoritative_source',false);
    END IF;
    SELECT coalesce(jsonb_agg(x ORDER BY x->>'due_at' NULLS LAST),'[]'::jsonb) INTO v_items
      FROM (SELECT jsonb_build_object('source','provider_work_package','id', w.id,
                     'reference', w.reference, 'title', coalesce(t.name, w.subject_module),
                     'status', w.state, 'due_at', w.due_at,
                     'route', '/provider/work-packages/' || w.id) x
              FROM public.provider_work_packages w
              LEFT JOIN public.regulatory_service_tasks t ON t.id = w.service_task_id
             WHERE public.provider_can_access_work_package(v_uid, w.id)
             ORDER BY w.due_at NULLS LAST LIMIT v_lim) s;
    RETURN jsonb_build_object('items', v_items,
      'counts', jsonb_build_object('provider_work_packages', jsonb_array_length(v_items)),
      'context','provider','read_model','my_work_queue','is_authoritative_source',false);
  END IF;

  SELECT coalesce(jsonb_agg(x),'[]'::jsonb) INTO v_items FROM (
    SELECT jsonb_build_object('source','application','id', a.id, 'reference', a.application_number,
             'title', a.license_type, 'status', a.status, 'due_at', NULL,
             'priority', a.priority, 'route', '/applications/' || a.id) x,
           a.updated_at AS ord
      FROM public.applications a
     WHERE a.assigned_to = v_uid AND a.status NOT IN ('draft','approved','rejected','cancelled')
       AND public.application_within_responsibility(v_uid,a.id)
     ORDER BY a.updated_at DESC LIMIT v_lim
  ) s;

  v_items := v_items || (
    SELECT coalesce(jsonb_agg(x),'[]'::jsonb) FROM (
      SELECT jsonb_build_object('source','complaint','id', c.id, 'reference', c.complaint_number,
               'title', c.subject, 'status', c.status, 'due_at', c.sla_due_at,
               'priority', c.priority, 'route', '/complaints/' || c.id) x
        FROM public.complaints c
       WHERE c.investigator_id = v_uid AND c.closed_at IS NULL
       ORDER BY c.sla_due_at NULLS LAST LIMIT v_lim) s);

  v_items := v_items || (
    SELECT coalesce(jsonb_agg(x),'[]'::jsonb) FROM (
      SELECT jsonb_build_object('source','complaint_task','id', t.id, 'reference', NULL,
               'title', t.title, 'status', t.status, 'due_at', t.due_date,
               'priority', t.priority, 'route', '/complaints/' || t.complaint_id) x
        FROM public.complaint_investigation_tasks t
       WHERE t.owner_id = v_uid AND upper(t.status) NOT IN ('COMPLETED','CANCELLED')
       ORDER BY t.due_date NULLS LAST LIMIT v_lim) s);

  v_items := v_items || (
    SELECT coalesce(jsonb_agg(x),'[]'::jsonb) FROM (
      SELECT jsonb_build_object('source','conduct_attention','id', ai.id, 'reference', ai.reference,
               'title', ai.title, 'status', ai.status, 'due_at', ai.target_review_date,
               'priority', coalesce(ai.confirmed_priority, ai.calculated_priority),
               'route', '/conduct/attention/' || ai.id) x
        FROM public.conduct_attention_items ai
       WHERE ai.owner_id = v_uid AND ai.closed_at IS NULL
       ORDER BY ai.target_review_date NULLS LAST LIMIT v_lim) s);

  v_items := v_items || (
    SELECT coalesce(jsonb_agg(x),'[]'::jsonb) FROM (
      SELECT jsonb_build_object('source','conduct_intervention','id', iv.id, 'reference', iv.reference,
               'title', iv.title, 'status', iv.status, 'due_at', iv.planned_end,
               'priority', NULL, 'route', '/conduct/interventions/' || iv.id) x
        FROM public.conduct_interventions iv
       WHERE iv.owner_id = v_uid AND iv.completed_at IS NULL
       ORDER BY iv.planned_end NULLS LAST LIMIT v_lim) s);

  v_items := v_items || (
    SELECT coalesce(jsonb_agg(x),'[]'::jsonb) FROM (
      SELECT jsonb_build_object('source','provider_work_package','id', w.id, 'reference', w.reference,
               'title', 'Provider submission awaiting internal acceptance', 'status', w.state,
               'due_at', w.due_at, 'priority', NULL,
               'route', '/admin/people-access?provider_package=' || w.id) x
        FROM public.provider_work_packages w
       WHERE w.state IN ('SUBMITTED','INTERNAL_REVIEW')
       ORDER BY w.submitted_at DESC NULLS LAST LIMIT v_lim) s);

  RETURN jsonb_build_object(
    'items', v_items,
    'counts', (SELECT coalesce(jsonb_object_agg(src, n),'{}'::jsonb)
                 FROM (SELECT it->>'source' AS src, count(*) AS n
                         FROM jsonb_array_elements(v_items) it GROUP BY 1) c),
    'context','internal',
    'read_model','my_work_queue',
    'is_authoritative_source', false);
END;
$function$;

CREATE OR REPLACE FUNCTION public.workflow_diagnostic_for_application(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_app record;
  v_inst record;
  v_steps jsonb;
  v_can jsonb;
BEGIN
  PERFORM public.application_responsibility_require(_application_id);
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('error','UNAUTHORIZED');
  END IF;

  SELECT id, application_number, status, workflow_id, current_step_id, license_type, regulator_id
    INTO v_app FROM public.applications WHERE id = _application_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','NOT_FOUND');
  END IF;

  SELECT id, workflow_id, current_step_id, status
    INTO v_inst FROM public.workflow_instances
   WHERE entity_id = _application_id AND entity_type='application'
   ORDER BY created_at DESC LIMIT 1;

  SELECT jsonb_agg(jsonb_build_object(
    'step_id', s.id, 'step_order', s.step_order, 'name', s.name,
    'approver_role_id', s.approver_role_id, 'role_name', r.name,
    'role_system_role', r.system_role,
    'legacy_approver_role', s.approver_role,
    'allowed_actions', s.allowed_actions,
    'is_current', (s.id = v_inst.current_step_id)
  ) ORDER BY s.step_order) INTO v_steps
  FROM public.approval_steps s
  LEFT JOIN public.roles r ON r.id = s.approver_role_id
  WHERE s.workflow_id = COALESCE(v_inst.workflow_id, v_app.workflow_id);

  IF v_inst.current_step_id IS NOT NULL THEN
    v_can := public.user_can_act_on_workflow_step(v_uid, v_inst.current_step_id);
  END IF;

  RETURN jsonb_build_object(
    'application', to_jsonb(v_app),
    'instance', to_jsonb(v_inst),
    'steps', COALESCE(v_steps, '[]'::jsonb),
    'can_act', v_can
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.decision_gate_status(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_eval RECORD;
  v_blockers int := 0;
  v_open_rfi int := 0;
  v_paid numeric := 0;
  v_gates jsonb := '[]'::jsonb;
  v_blocking int := 0;
  v_fp jsonb;
BEGIN
  PERFORM public.application_responsibility_require(_application_id);
  SELECT * INTO v_eval
  FROM public.sufficiency_evaluations
  WHERE application_id = _application_id
  ORDER BY evaluated_at DESC
  LIMIT 1;

  IF v_eval.id IS NOT NULL THEN
    SELECT count(*) INTO v_blockers
    FROM public.sufficiency_evaluation_results r
    WHERE r.evaluation_id = v_eval.id
      AND r.status = 'fail'
      AND r.severity = 'blocker'
      AND NOT EXISTS (SELECT 1 FROM public.sufficiency_overrides o WHERE o.evaluation_result_id = r.id);
  END IF;

  SELECT count(*) INTO v_open_rfi
  FROM public.application_rfis
  WHERE application_id = _application_id AND status = 'open';

  SELECT coalesce(sum(amount), 0) INTO v_paid
  FROM public.payments
  WHERE application_id = _application_id AND status IN ('paid','completed','verified','success');

  v_fp := public.application_fp_gate(_application_id);

  v_gates := v_gates || jsonb_build_object(
    'key', 'sufficiency_blockers',
    'label', 'Sufficiency blockers resolved or overridden',
    'blocking', true,
    'passed', (v_eval.id IS NOT NULL AND v_blockers = 0),
    'detail', CASE
      WHEN v_eval.id IS NULL THEN 'No sufficiency evaluation has been run'
      WHEN v_blockers > 0 THEN v_blockers || ' unresolved blocker(s)'
      ELSE 'All blockers cleared' END);

  v_gates := v_gates || jsonb_build_object(
    'key', 'open_rfis',
    'label', 'No open requests for information',
    'blocking', true,
    'passed', (v_open_rfi = 0),
    'detail', CASE WHEN v_open_rfi > 0 THEN v_open_rfi || ' open RFI(s)' ELSE 'None open' END);

  v_gates := v_gates || jsonb_build_object(
    'key', 'fit_and_proper',
    'label', 'Required fit & proper assessments determined',
    'blocking', true,
    'passed', NOT coalesce((v_fp->>'blocking')::boolean, false),
    'detail', CASE
      WHEN NOT coalesce((v_fp->>'required')::boolean, false) THEN 'No fit & proper assessment required'
      ELSE coalesce(v_fp->>'pending','0') || ' pending, ' || coalesce(v_fp->>'adverse','0') || ' adverse'
           || ' (' || coalesce(v_fp->>'linkage','none') || ' linkage)' END,
    'evidence', v_fp);

  v_gates := v_gates || jsonb_build_object(
    'key', 'payment',
    'label', 'Application fees settled',
    'blocking', false,
    'passed', (v_paid > 0),
    'detail', CASE WHEN v_paid > 0 THEN 'Settled amount ' || v_paid::text ELSE 'No settled payment recorded' END);

  SELECT count(*) INTO v_blocking
  FROM jsonb_array_elements(v_gates) g
  WHERE (g->>'blocking')::boolean AND NOT (g->>'passed')::boolean;

  RETURN jsonb_build_object(
    'application_id', _application_id,
    'ready', v_blocking = 0,
    'blocking_unmet', v_blocking,
    'evaluated_at', now(),
    'gates', v_gates);
END;
$function$;

CREATE OR REPLACE FUNCTION public.fp_staff_covers(_user uuid, _regulators uuid[], _any boolean DEFAULT false)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _user IS NOT NULL AND (
    public.is_super_admin(_user)
    OR (NOT public.staff_module_ended(_user,'fit_and_proper') AND cardinality(COALESCE(_regulators,'{}'::uuid[])) > 0
        AND CASE WHEN _any THEN _regulators && public.sec_user_regulators(_user)
                 ELSE _regulators <@ public.sec_user_regulators(_user) END));
$function$;

CREATE OR REPLACE FUNCTION public.fp_regulator_visible(_row_regulator_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(auth.uid())
      OR (NOT public.staff_module_ended(auth.uid(),'fit_and_proper') AND _row_regulator_id IS NOT NULL
          AND _row_regulator_id = ANY(public.sec_user_regulators(auth.uid())));
$function$;

CREATE OR REPLACE FUNCTION public.complaint_read_within_portfolio(_uid uuid, _regulator_id uuid, _licensee_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  fn uuid := public.regulatory_function_for_module('complaint_management');
  applicable boolean;
  regs uuid[];
BEGIN
  IF _uid IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_uid) THEN RETURN true; END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.staff_portfolios sp
    WHERE sp.user_id = _uid AND sp.status = 'active'
      AND sp.effective_from <= now()
      AND (sp.effective_to IS NULL OR sp.effective_to > now())
      AND (sp.regulatory_function_id IS NULL OR fn IS NULL OR sp.regulatory_function_id = fn)
  ) INTO applicable;

  IF applicable THEN
    RETURN public.staff_portfolio_allows(
      _uid, _regulator_id, fn,
      (SELECT l.sector_id FROM public.licensees l WHERE l.id = _licensee_id),
      (SELECT l.sub_sector_id FROM public.licensees l WHERE l.id = _licensee_id),
      _licensee_id);
  END IF;

  IF public.staff_module_ended(_uid,'complaint_management') THEN RETURN false; END IF;

  -- No applicable portfolio: home regulator, any current portfolio regulator,
  -- or regulators explicitly scoped on the role. No regulator means no reach.
  regs := public.sec_user_regulators(_uid)
          || COALESCE(ARRAY(
               SELECT x::uuid FROM jsonb_array_elements_text(
                 public.user_regulator_scope_for(_uid, 'complaint_management', 'view') -> 'regulators') x), '{}'::uuid[]);
  IF cardinality(regs) = 0 THEN RETURN false; END IF;
  RETURN _regulator_id IS NULL OR _regulator_id = ANY (regs);
END;
$function$;

CREATE OR REPLACE FUNCTION public.can_read_examination(_user_id uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT
    public.is_super_admin(_user_id)
    OR (public.has_permission(_user_id, 'inspection_management', 'view_all_entities') AND NOT public.staff_module_ended(_user_id,'inspection_management'))
    OR (public.has_permission(_user_id, 'prudential_supervision', 'view_all_entities') AND NOT public.staff_module_ended(_user_id,'prudential_supervision'))
    OR (
      public.has_permission(_user_id, 'inspection_management', 'view') AND NOT public.staff_module_ended(_user_id,'inspection_management')
      AND (_entity_id IS NULL
           OR public.user_has_entity_assignment(_user_id, _entity_id,
                public.regulatory_function_for_module('inspection_management')))
    )
    OR (
      public.has_permission(_user_id, 'prudential_supervision', 'view') AND NOT public.staff_module_ended(_user_id,'prudential_supervision')
      AND (_entity_id IS NULL
           OR public.user_has_entity_assignment(_user_id, _entity_id,
                public.regulatory_function_for_module('prudential_supervision')))
    );
$function$;

CREATE OR REPLACE FUNCTION public.payment_finance_can_read(_uid uuid, _payment_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _uid IS NOT NULL
     AND public.has_permission(_uid, 'fee_management', 'verify_payment')
     AND NOT EXISTS (SELECT 1 FROM public.payments pr WHERE pr.id=_payment_id AND pr.application_id IS NOT NULL AND NOT public.application_within_responsibility(_uid,pr.application_id))
     AND EXISTS (
       SELECT 1
         FROM public.payments p
         LEFT JOIN public.applications a ON a.id = p.application_id
         LEFT JOIN public.enforcement_actions ea
                ON p.application_id IS NULL
               AND p.subject_type = 'enforcement_penalty'
               AND ea.id = p.subject_id
        WHERE p.id = _payment_id
          AND COALESCE(a.regulator_id, ea.penalty_regulator_id) IS NOT NULL
          AND public.sec_actor_covers_regulators(_uid, ARRAY[COALESCE(a.regulator_id, ea.penalty_regulator_id)])
     );
$function$;

CREATE OR REPLACE FUNCTION public.user_meets_assignment_eligibility(_user_id uuid, _function_id uuid, _role_type text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE fn record; req record;
BEGIN
  IF _user_id IS NULL OR _function_id IS NULL THEN RETURN false; END IF;
  SELECT * INTO fn FROM public.regulatory_functions
   WHERE id = _function_id AND status = 'active';
  IF fn IS NULL THEN RETURN false; END IF;
  IF public.staff_function_ended(_user_id,_function_id) THEN RETURN false; END IF;

  SELECT * INTO req FROM public.regulatory_function_assignment_requirements r
   WHERE r.regulatory_function_id = _function_id
     AND r.assignment_role_type = _role_type
     AND r.status = 'active'
     AND r.effective_from <= now()
     AND (r.effective_to IS NULL OR r.effective_to > now())
   ORDER BY r.effective_from DESC LIMIT 1;

  IF req IS NULL THEN
    -- no activated requirement: preserve certified behaviour
    RETURN fn.module_key IS NULL
        OR public.has_permission(_user_id, fn.module_key, 'view');
  END IF;

  RETURN public.has_permission(_user_id,
           COALESCE(req.required_module_key, fn.module_key),
           COALESCE(req.required_permission_key, 'view'));
END;
$function$;

CREATE OR REPLACE FUNCTION public.supervisory_work_item_assign(_work_key text, _assigned_to uuid DEFAULT NULL::uuid, _assigned_team uuid DEFAULT NULL::uuid, _note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid := auth.uid();
  _item record;
  _manager boolean;
BEGIN
  IF _uid IS NULL THEN
    RAISE EXCEPTION 'not_authorized: authentication required' USING ERRCODE = '42501';
  END IF;
  IF NOT public.is_internal_staff(_uid) THEN
    RAISE EXCEPTION 'not_authorized: assigning supervisory work is restricted to internal staff' USING ERRCODE = '42501';
  END IF;
  IF _assigned_to IS NULL AND _assigned_team IS NULL THEN
    RAISE EXCEPTION 'invalid_input: an officer or a team must be supplied' USING ERRCODE = '22023';
  END IF;

  SELECT w.work_key, w.domain_code, w.effective_owner_id, w.is_unassigned, w.work_type, w.source_id, w.entity_id
    INTO _item
    FROM public.supervisory_work_item w
   WHERE w.work_key = _work_key
   LIMIT 1;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'not_found: this work item is not open or is outside your access' USING ERRCODE = 'PT404';
  END IF;

  _manager := public.has_any_permission(_uid, ARRAY[
      'supervisory_spine.edit','supervisory_spine.assign','aml_supervision.assessment_manage',
      'aml_supervision.remediation_manage','prudential_supervision.manage_remediation',
      'market_conduct.approve','inspection_management.edit']);

  IF NOT _manager THEN
    -- Without a working right: only pass on an item that is already yours. Never AML/CFT, never a team.
    IF COALESCE(_item.domain_code,'') = 'AML_CFT'
       OR _assigned_team IS NOT NULL
       OR _assigned_to IS NULL
       OR _assigned_to = _uid
       OR _item.effective_owner_id IS DISTINCT FROM _uid THEN
      RAISE EXCEPTION 'not_authorized: you can pass on your own work; taking or assigning other work needs a supervisory right'
        USING ERRCODE = '42501';
    END IF;
  END IF;

  IF _assigned_to IS NOT NULL AND NOT public.is_internal_staff(_assigned_to) THEN
    RAISE EXCEPTION 'invalid_input: the chosen person is not an internal staff member' USING ERRCODE = '22023';
  END IF;
  IF _assigned_to IS NOT NULL AND NOT public.staff_work_item_assignee_ok(_assigned_to,_item.work_type,_item.domain_code,_item.source_id,_item.entity_id) THEN
    RAISE EXCEPTION 'invalid_input: the chosen person has no current responsibility for this work' USING ERRCODE = '22023';
  END IF;
  IF _assigned_team IS NOT NULL AND NOT EXISTS (
       SELECT 1 FROM public.regulatory_teams t
        WHERE t.id = _assigned_team AND COALESCE(t.status,'active') = 'active'
          AND (t.effective_to IS NULL OR t.effective_to > now())) THEN
    RAISE EXCEPTION 'invalid_input: the chosen team is not active' USING ERRCODE = '22023';
  END IF;
  IF (_assigned_team IS NOT NULL OR _assigned_to IS DISTINCT FROM _uid)
     AND length(btrim(COALESCE(_note,''))) < 5 THEN
    RAISE EXCEPTION 'invalid_input: a note of at least 5 characters is required' USING ERRCODE = '22023';
  END IF;

  PERFORM set_config('app.work_assign_checked', _work_key, true);
  RETURN public.supervisory_work_item_assign_apply(_work_key, _assigned_to, _assigned_team, _note);
END $function$;

CREATE OR REPLACE FUNCTION public.second_factor_request_gate()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_path text;
BEGIN
  -- Observable marker that the gate ran for this request.
  PERFORM set_config('response.headers', '[{"X-Second-Factor-Gate": "on"}]', true);
  IF auth.uid() IS NULL THEN
    RETURN;  -- signed-out visitor or trusted backend credential
  END IF;
  IF public.auth_session_locked() THEN
    RAISE EXCEPTION 'ACCOUNT_LOCKED'
      USING ERRCODE = '42501', HINT = 'Sign-in for this account is temporarily locked.';
  END IF;
  IF public.second_factor_satisfied() THEN
    PERFORM public.staff_function_request_gate(COALESCE(current_setting('request.path', true), ''));
    RETURN;
  END IF;
  v_path := COALESCE(current_setting('request.path', true), '');
  IF v_path IN ('/rpc/second_factor_satisfied', '/rpc/second_factor_revoke_current') THEN
    RETURN;
  END IF;
  RAISE EXCEPTION 'SECOND_FACTOR_REQUIRED'
    USING ERRCODE = '42501', HINT = 'Complete the sign-in code check for this session.';
END;
$function$;

CREATE OR REPLACE FUNCTION public.staff_portfolio_allows(_user_id uuid, _regulator_id uuid, _function_id uuid, _sector_id uuid, _sub_sector_id uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE applicable boolean;
BEGIN
 IF _function_id=(SELECT id FROM public.regulatory_functions WHERE module_key='aml_supervision') THEN

  IF _user_id IS NULL THEN RETURN false; END IF;

  -- "applicable" = active, in-date, and either scoped to this regulatory
  -- function or deliberately function-neutral (regulatory_function_id IS NULL).
  SELECT EXISTS (
    SELECT 1 FROM public.staff_portfolios sp
    WHERE sp.user_id = _user_id AND sp.status = 'active'
      AND sp.effective_from <= now()
      AND (sp.effective_to IS NULL OR sp.effective_to > now())
      AND (sp.regulatory_function_id IS NULL
           OR _function_id IS NULL
           OR sp.regulatory_function_id = _function_id)
  ) INTO applicable;

  -- No applicable portfolio for this function: portfolios do not restrict.
  IF NOT applicable THEN RETURN true; END IF;

  RETURN EXISTS (
    SELECT 1 FROM public.staff_portfolios sp
    WHERE sp.user_id = _user_id AND sp.status = 'active'
      AND sp.effective_from <= now()
      AND (sp.effective_to IS NULL OR sp.effective_to > now())
      AND (sp.regulatory_function_id IS NULL
           OR _function_id IS NULL
           OR sp.regulatory_function_id = _function_id)
      AND (_regulator_id IS NULL OR sp.regulator_id = _regulator_id)
      AND (
        NOT EXISTS (SELECT 1 FROM public.staff_portfolio_scopes s WHERE s.portfolio_id = sp.id AND s.ended_at IS NULL)
        OR EXISTS (
          SELECT 1 FROM public.staff_portfolio_scopes s
          WHERE s.portfolio_id = sp.id AND s.ended_at IS NULL
            AND (
              (s.scope_kind = 'sector'     AND _sector_id     IS NOT NULL AND s.sector_id     = _sector_id)
              OR (s.scope_kind = 'sub_sector' AND _sub_sector_id IS NOT NULL AND s.sub_sector_id = _sub_sector_id)
              OR (s.scope_kind = 'entity'     AND _entity_id     IS NOT NULL AND s.entity_id     = _entity_id)
            )
        )
      )
  );

 END IF;
 IF _user_id IS NULL THEN RETURN false; END IF;
 -- No particular area of work named: an ended responsibility in one area never closes the others.
 IF _function_id IS NULL AND NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user_id AND p.status='active' AND p.effective_from<=now() AND (p.effective_to IS NULL OR p.effective_to>now())) THEN RETURN true; END IF;
 -- Never had one, or only a planned one that has not started: existing access is unchanged.
 IF NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user_id AND (p.regulatory_function_id IS NULL OR _function_id IS NULL OR p.regulatory_function_id=_function_id) AND public.staff_portfolio_started(p)) THEN RETURN true; END IF;
 RETURN EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user_id AND p.status='active' AND p.effective_from<=now() AND (p.effective_to IS NULL OR p.effective_to>now()) AND (p.regulatory_function_id IS NULL OR _function_id IS NULL OR p.regulatory_function_id=_function_id) AND (_regulator_id IS NULL OR p.regulator_id=_regulator_id) AND (p.coverage_mode='all' OR EXISTS(SELECT 1 FROM public.staff_portfolio_scopes s WHERE s.portfolio_id=p.id AND s.ended_at IS NULL AND COALESCE(s.effective_from,p.effective_from)<=now() AND (COALESCE(s.effective_to,p.effective_to) IS NULL OR COALESCE(s.effective_to,p.effective_to)>now()) AND ((s.scope_kind='sector' AND s.sector_id=_sector_id) OR (s.scope_kind='sub_sector' AND s.sub_sector_id=_sub_sector_id) OR(s.scope_kind='entity' AND s.entity_id=_entity_id)))));
END $function$;

CREATE OR REPLACE FUNCTION public.staff_work_allocation_aml_legacy(_user_id uuid, _regulator_id uuid DEFAULT NULL::uuid, _regulatory_function_id uuid DEFAULT NULL::uuid, _entity_id uuid DEFAULT NULL::uuid, _sector_id uuid DEFAULT NULL::uuid, _sub_sector_id uuid DEFAULT NULL::uuid, _service_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_policy jsonb;
  v_mode text;
  v_named text;
  v_team boolean := false;
  v_portfolio boolean := false;
  v_named_owner boolean := false;
  v_reasons jsonb := '[]'::jsonb;
  v_allowed boolean := false;
BEGIN
  IF _user_id IS NULL OR NOT public.is_internal_staff(_user_id) THEN
    RETURN jsonb_build_object('can_take', false, 'reasons',
      jsonb_build_array('actor_not_internal_staff'));
  END IF;

  v_policy := public.resolve_work_allocation_policy(_regulator_id, _regulatory_function_id,
                                                    _sector_id, _sub_sector_id, _service_id);
  v_mode := v_policy->>'allocation_mode';
  v_named := v_policy->>'named_relationship_policy';

  -- Team coverage via the officer's active team memberships and team mandates.
  SELECT EXISTS (
    SELECT 1
      FROM public.regulatory_team_members m
      JOIN public.regulatory_teams t ON t.id = m.team_id
     WHERE m.user_id = _user_id
       AND m.status = 'active'
       AND (m.effective_to IS NULL OR m.effective_to > now())
       AND t.status = 'active'
       AND (_regulator_id IS NULL OR t.regulator_id = _regulator_id)
       AND (_regulatory_function_id IS NULL
            OR t.regulatory_function_id IS NULL
            OR t.regulatory_function_id = _regulatory_function_id
            OR EXISTS (SELECT 1 FROM public.regulatory_team_mandates tm
                        JOIN public.regulator_mandates rm ON rm.id = tm.regulator_mandate_id
                       WHERE tm.team_id = t.id
                         AND (tm.effective_to IS NULL OR tm.effective_to > now())
                         AND rm.regulatory_function_id = _regulatory_function_id
                         AND rm.status = 'active'))
  ) INTO v_team;

  -- Portfolio coverage: sector / sub-sector / named entity scope.
  SELECT EXISTS (
    SELECT 1
      FROM public.staff_portfolios sp
      LEFT JOIN public.staff_portfolio_scopes ss ON ss.portfolio_id = sp.id AND ss.ended_at IS NULL
     WHERE sp.user_id = _user_id
       AND sp.status = 'active'
       AND (sp.effective_to IS NULL OR sp.effective_to > now())
       AND (_regulator_id IS NULL OR sp.regulator_id = _regulator_id)
       AND (_regulatory_function_id IS NULL OR sp.regulatory_function_id IS NULL
            OR sp.regulatory_function_id = _regulatory_function_id)
       AND (
         ss.id IS NULL
         OR (ss.entity_id IS NOT NULL AND ss.entity_id = _entity_id)
         OR (ss.sub_sector_id IS NOT NULL AND ss.sub_sector_id = _sub_sector_id)
         OR (ss.sector_id IS NOT NULL AND ss.sector_id = _sector_id)
       )
  ) INTO v_portfolio;

  -- Named entity supervision ownership (canonical register, unchanged).
  IF _entity_id IS NOT NULL THEN
    SELECT EXISTS (
      SELECT 1 FROM public.entity_supervision_assignments a
       WHERE a.entity_id = _entity_id
         AND a.status = 'active'
         AND (a.effective_to IS NULL OR a.effective_to > now())
         AND (a.lead_supervisor_user_id = _user_id
              OR a.alternate_supervisor_user_id = _user_id)
    ) INTO v_named_owner;
  END IF;

  v_allowed := CASE v_mode
    WHEN 'TEAM_POOL'   THEN v_team
    WHEN 'PORTFOLIO'   THEN v_portfolio
    WHEN 'NAMED_ENTITY' THEN v_named_owner
    WHEN 'CASE_ONLY'   THEN true          -- case assignment alone governs; module RPC decides
    ELSE (v_team OR v_portfolio OR v_named_owner)   -- HYBRID
  END;

  IF v_named = 'REQUIRED' AND _entity_id IS NOT NULL AND NOT v_named_owner THEN
    v_allowed := false;
    v_reasons := v_reasons || jsonb_build_array('named_relationship_required');
  END IF;

  IF NOT v_allowed AND v_reasons = '[]'::jsonb THEN
    v_reasons := v_reasons || jsonb_build_array('no_coverage_for_allocation_mode:' || v_mode);
  END IF;

  RETURN jsonb_build_object(
    'can_take', v_allowed,
    'allocation_mode', v_mode,
    'named_relationship_policy', v_named,
    'routing_mode', v_policy->>'routing_mode',
    'team_coverage', v_team,
    'portfolio_coverage', v_portfolio,
    'named_owner', v_named_owner,
    'policy_source', v_policy->>'source',
    'reasons', v_reasons,
    'note', 'coverage only — not a permission or decision authority');
END;
$function$;

-- Records of an area of work are closed to staff whose every responsibility for it has ended.
DROP POLICY IF EXISTS staff_function_open ON public.complaint_correspondence;
CREATE POLICY staff_function_open ON public.complaint_correspondence AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['complaint_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['complaint_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.complaint_evidence;
CREATE POLICY staff_function_open ON public.complaint_evidence AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['complaint_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['complaint_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.complaint_investigation_tasks;
CREATE POLICY staff_function_open ON public.complaint_investigation_tasks AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['complaint_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['complaint_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.complaints;
CREATE POLICY staff_function_open ON public.complaints AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['complaint_management'])) OR complainant_id = (SELECT auth.uid())) WITH CHECK((SELECT public.staff_modules_open(ARRAY['complaint_management'])) OR complainant_id = (SELECT auth.uid()));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_actions;
CREATE POLICY staff_function_open ON public.conduct_actions AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_alerts;
CREATE POLICY staff_function_open ON public.conduct_alerts AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_closure_breaches;
CREATE POLICY staff_function_open ON public.conduct_closure_breaches AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct_investigation']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct_investigation'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_cluster_history;
CREATE POLICY staff_function_open ON public.conduct_cluster_history AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_cluster_members;
CREATE POLICY staff_function_open ON public.conduct_cluster_members AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_cluster_metrics;
CREATE POLICY staff_function_open ON public.conduct_cluster_metrics AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_clusters;
CREATE POLICY staff_function_open ON public.conduct_clusters AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_emerging_risks;
CREATE POLICY staff_function_open ON public.conduct_emerging_risks AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_evidence;
CREATE POLICY staff_function_open ON public.conduct_evidence AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct_investigation']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct_investigation'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_evidence_pack_exports;
CREATE POLICY staff_function_open ON public.conduct_evidence_pack_exports AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_evidence_pack_versions;
CREATE POLICY staff_function_open ON public.conduct_evidence_pack_versions AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_evidence_packs;
CREATE POLICY staff_function_open ON public.conduct_evidence_packs AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_findings;
CREATE POLICY staff_function_open ON public.conduct_findings AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_interview_attachments;
CREATE POLICY staff_function_open ON public.conduct_interview_attachments AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct_investigation']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct_investigation'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_interview_participants;
CREATE POLICY staff_function_open ON public.conduct_interview_participants AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct_investigation']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct_investigation'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_interviews;
CREATE POLICY staff_function_open ON public.conduct_interviews AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct_investigation']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct_investigation'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_investigation_closures;
CREATE POLICY staff_function_open ON public.conduct_investigation_closures AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct_investigation']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct_investigation'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_investigations;
CREATE POLICY staff_function_open ON public.conduct_investigations AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_monitoring_results;
CREATE POLICY staff_function_open ON public.conduct_monitoring_results AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_monitoring_reviews;
CREATE POLICY staff_function_open ON public.conduct_monitoring_reviews AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct_investigation']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct_investigation'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_monitoring_rule_runs;
CREATE POLICY staff_function_open ON public.conduct_monitoring_rule_runs AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_post_closure_monitoring;
CREATE POLICY staff_function_open ON public.conduct_post_closure_monitoring AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct_investigation']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct_investigation'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_priority_runs;
CREATE POLICY staff_function_open ON public.conduct_priority_runs AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_priority_scores;
CREATE POLICY staff_function_open ON public.conduct_priority_scores AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_reporting_adopted_narratives;
CREATE POLICY staff_function_open ON public.conduct_reporting_adopted_narratives AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_signal_alert_links;
CREATE POLICY staff_function_open ON public.conduct_signal_alert_links AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_signal_events;
CREATE POLICY staff_function_open ON public.conduct_signal_events AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_signal_evidence;
CREATE POLICY staff_function_open ON public.conduct_signal_evidence AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_signal_history;
CREATE POLICY staff_function_open ON public.conduct_signal_history AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.conduct_signals;
CREATE POLICY staff_function_open ON public.conduct_signals AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.enforcement_actions;
CREATE POLICY staff_function_open ON public.enforcement_actions AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['enforcement_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['enforcement_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.enforcement_appeals;
CREATE POLICY staff_function_open ON public.enforcement_appeals AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['enforcement_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['enforcement_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.enforcement_case_events;
CREATE POLICY staff_function_open ON public.enforcement_case_events AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['enforcement_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['enforcement_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.enforcement_compliance_evidence;
CREATE POLICY staff_function_open ON public.enforcement_compliance_evidence AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['enforcement_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['enforcement_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.enforcement_obligations;
CREATE POLICY staff_function_open ON public.enforcement_obligations AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['enforcement_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['enforcement_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.enforcement_penalty_payments;
CREATE POLICY staff_function_open ON public.enforcement_penalty_payments AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['enforcement_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['enforcement_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.enforcement_representations;
CREATE POLICY staff_function_open ON public.enforcement_representations AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['enforcement_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['enforcement_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.entity_identity_resolution_events;
CREATE POLICY staff_function_open ON public.entity_identity_resolution_events AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['onboarding']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['onboarding'])));
DROP POLICY IF EXISTS staff_function_open ON public.entity_reporting_obligations;
CREATE POLICY staff_function_open ON public.entity_reporting_obligations AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.entity_risk_state;
CREATE POLICY staff_function_open ON public.entity_risk_state AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.entity_risk_state_movement;
CREATE POLICY staff_function_open ON public.entity_risk_state_movement AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.examination_data_requests;
CREATE POLICY staff_function_open ON public.examination_data_requests AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['inspection_management','prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['inspection_management','prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.examination_events;
CREATE POLICY staff_function_open ON public.examination_events AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['inspection_management','prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['inspection_management','prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.examination_exit_meetings;
CREATE POLICY staff_function_open ON public.examination_exit_meetings AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['inspection_management','prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['inspection_management','prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.examination_findings;
CREATE POLICY staff_function_open ON public.examination_findings AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.examination_origin;
CREATE POLICY staff_function_open ON public.examination_origin AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.examination_reports;
CREATE POLICY staff_function_open ON public.examination_reports AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['inspection_management','prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['inspection_management','prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.examination_scope_area;
CREATE POLICY staff_function_open ON public.examination_scope_area AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.examination_scope_dimension;
CREATE POLICY staff_function_open ON public.examination_scope_dimension AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.examination_scoping;
CREATE POLICY staff_function_open ON public.examination_scoping AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['inspection_management','prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['inspection_management','prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.examination_team_members;
CREATE POLICY staff_function_open ON public.examination_team_members AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['inspection_management','prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['inspection_management','prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.examination_workpapers;
CREATE POLICY staff_function_open ON public.examination_workpapers AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['inspection_management','prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['inspection_management','prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.examinations;
CREATE POLICY staff_function_open ON public.examinations AS RESTRICTIVE FOR ALL TO authenticated USING(upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['market_conduct']))) OR (upper(COALESCE(domain_code,'PRUDENTIAL')) NOT IN ('AML_CFT','AML','CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['prudential_supervision','inspection_management'])))) WITH CHECK(upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['market_conduct']))) OR (upper(COALESCE(domain_code,'PRUDENTIAL')) NOT IN ('AML_CFT','AML','CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['prudential_supervision','inspection_management']))));
DROP POLICY IF EXISTS staff_function_open ON public.financial_group_members;
CREATE POLICY staff_function_open ON public.financial_group_members AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.financial_groups;
CREATE POLICY staff_function_open ON public.financial_groups AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.fp_appeals;
CREATE POLICY staff_function_open ON public.fp_appeals AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['fit_and_proper']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['fit_and_proper'])));
DROP POLICY IF EXISTS staff_function_open ON public.fp_assessments;
CREATE POLICY staff_function_open ON public.fp_assessments AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['fit_and_proper']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['fit_and_proper'])));
DROP POLICY IF EXISTS staff_function_open ON public.fp_committee_decision_snapshots;
CREATE POLICY staff_function_open ON public.fp_committee_decision_snapshots AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['fit_and_proper']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['fit_and_proper'])));
DROP POLICY IF EXISTS staff_function_open ON public.fp_committee_members;
CREATE POLICY staff_function_open ON public.fp_committee_members AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['fit_and_proper']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['fit_and_proper'])));
DROP POLICY IF EXISTS staff_function_open ON public.fp_committee_recusals;
CREATE POLICY staff_function_open ON public.fp_committee_recusals AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['fit_and_proper']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['fit_and_proper'])));
DROP POLICY IF EXISTS staff_function_open ON public.fp_committee_votes;
CREATE POLICY staff_function_open ON public.fp_committee_votes AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['fit_and_proper']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['fit_and_proper'])));
DROP POLICY IF EXISTS staff_function_open ON public.fp_committees;
CREATE POLICY staff_function_open ON public.fp_committees AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['fit_and_proper']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['fit_and_proper'])));
DROP POLICY IF EXISTS staff_function_open ON public.fp_condition_events;
CREATE POLICY staff_function_open ON public.fp_condition_events AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['fit_and_proper']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['fit_and_proper'])));
DROP POLICY IF EXISTS staff_function_open ON public.fp_condition_evidence;
CREATE POLICY staff_function_open ON public.fp_condition_evidence AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['fit_and_proper']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['fit_and_proper'])));
DROP POLICY IF EXISTS staff_function_open ON public.fp_conditions;
CREATE POLICY staff_function_open ON public.fp_conditions AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['fit_and_proper']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['fit_and_proper'])));
DROP POLICY IF EXISTS staff_function_open ON public.fp_determinations;
CREATE POLICY staff_function_open ON public.fp_determinations AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['fit_and_proper']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['fit_and_proper'])));
DROP POLICY IF EXISTS staff_function_open ON public.fp_findings;
CREATE POLICY staff_function_open ON public.fp_findings AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['fit_and_proper']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['fit_and_proper'])));
DROP POLICY IF EXISTS staff_function_open ON public.fp_individual_roles;
CREATE POLICY staff_function_open ON public.fp_individual_roles AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['fit_and_proper']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['fit_and_proper'])));
DROP POLICY IF EXISTS staff_function_open ON public.fp_individuals;
CREATE POLICY staff_function_open ON public.fp_individuals AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['fit_and_proper']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['fit_and_proper'])));
DROP POLICY IF EXISTS staff_function_open ON public.fp_manual_screening_tasks;
CREATE POLICY staff_function_open ON public.fp_manual_screening_tasks AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['fit_and_proper']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['fit_and_proper'])));
DROP POLICY IF EXISTS staff_function_open ON public.fp_monitoring_events;
CREATE POLICY staff_function_open ON public.fp_monitoring_events AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['fit_and_proper']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['fit_and_proper'])));
DROP POLICY IF EXISTS staff_function_open ON public.fp_screening_runs;
CREATE POLICY staff_function_open ON public.fp_screening_runs AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['fit_and_proper']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['fit_and_proper'])));
DROP POLICY IF EXISTS staff_function_open ON public.fp_task_evidence;
CREATE POLICY staff_function_open ON public.fp_task_evidence AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['fit_and_proper']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['fit_and_proper'])));
DROP POLICY IF EXISTS staff_function_open ON public.group_consolidated_snapshots;
CREATE POLICY staff_function_open ON public.group_consolidated_snapshots AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.group_consolidation_runs;
CREATE POLICY staff_function_open ON public.group_consolidation_runs AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.group_ewi_alerts;
CREATE POLICY staff_function_open ON public.group_ewi_alerts AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.group_risk_scores;
CREATE POLICY staff_function_open ON public.group_risk_scores AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.inspection_findings;
CREATE POLICY staff_function_open ON public.inspection_findings AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['inspection_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['inspection_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.inspections;
CREATE POLICY staff_function_open ON public.inspections AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['inspection_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['inspection_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.intragroup_exposures;
CREATE POLICY staff_function_open ON public.intragroup_exposures AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.license_condition_evidence;
CREATE POLICY staff_function_open ON public.license_condition_evidence AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['license_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['license_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.license_decisions;
CREATE POLICY staff_function_open ON public.license_decisions AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['license_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['license_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.license_expiry_sweep_runs;
CREATE POLICY staff_function_open ON public.license_expiry_sweep_runs AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['license_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['license_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.license_lifecycle_matters;
CREATE POLICY staff_function_open ON public.license_lifecycle_matters AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['license_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['license_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.license_matter_notices;
CREATE POLICY staff_function_open ON public.license_matter_notices AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['license_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['license_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.license_matter_representations;
CREATE POLICY staff_function_open ON public.license_matter_representations AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['license_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['license_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.onboarding_alert_signals;
CREATE POLICY staff_function_open ON public.onboarding_alert_signals AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['onboarding']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['onboarding'])));
DROP POLICY IF EXISTS staff_function_open ON public.payment_oversight_events;
CREATE POLICY staff_function_open ON public.payment_oversight_events AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.payment_retail_volumes;
CREATE POLICY staff_function_open ON public.payment_retail_volumes AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.payment_system_incidents;
CREATE POLICY staff_function_open ON public.payment_system_incidents AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.payment_system_operators;
CREATE POLICY staff_function_open ON public.payment_system_operators AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.pfmi_assessments;
CREATE POLICY staff_function_open ON public.pfmi_assessments AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.post_license_acknowledgements;
CREATE POLICY staff_function_open ON public.post_license_acknowledgements AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['license_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['license_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.post_license_effects;
CREATE POLICY staff_function_open ON public.post_license_effects AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['license_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['license_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.prudential_action_events;
CREATE POLICY staff_function_open ON public.prudential_action_events AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.prudential_action_responses;
CREATE POLICY staff_function_open ON public.prudential_action_responses AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.prudential_actions;
CREATE POLICY staff_function_open ON public.prudential_actions AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['inspection_management','prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['inspection_management','prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.prudential_assessment_component_ratings;
CREATE POLICY staff_function_open ON public.prudential_assessment_component_ratings AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.prudential_assessment_components;
CREATE POLICY staff_function_open ON public.prudential_assessment_components AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.prudential_assessments;
CREATE POLICY staff_function_open ON public.prudential_assessments AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.prudential_detection_runs;
CREATE POLICY staff_function_open ON public.prudential_detection_runs AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.prudential_escalations;
CREATE POLICY staff_function_open ON public.prudential_escalations AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.prudential_ewi_alerts;
CREATE POLICY staff_function_open ON public.prudential_ewi_alerts AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.prudential_risk_of_record;
CREATE POLICY staff_function_open ON public.prudential_risk_of_record AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.prudential_stress_events;
CREATE POLICY staff_function_open ON public.prudential_stress_events AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.prudential_stress_scenario_contributors;
CREATE POLICY staff_function_open ON public.prudential_stress_scenario_contributors AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.prudential_stress_scenario_runs;
CREATE POLICY staff_function_open ON public.prudential_stress_scenario_runs AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.registration_journey_events;
CREATE POLICY staff_function_open ON public.registration_journey_events AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['onboarding']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['onboarding'])));
DROP POLICY IF EXISTS staff_function_open ON public.registrations;
CREATE POLICY staff_function_open ON public.registrations AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['registration_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['registration_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.regulated_establishment_events;
CREATE POLICY staff_function_open ON public.regulated_establishment_events AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['license_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['license_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.regulated_establishments;
CREATE POLICY staff_function_open ON public.regulated_establishments AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['license_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['license_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.reporting_periods;
CREATE POLICY staff_function_open ON public.reporting_periods AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_audit_log;
CREATE POLICY staff_function_open ON public.return_audit_log AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_comments;
CREATE POLICY staff_function_open ON public.return_comments AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_consolidated_analysis;
CREATE POLICY staff_function_open ON public.return_consolidated_analysis AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_data_revisions;
CREATE POLICY staff_function_open ON public.return_data_revisions AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_documents;
CREATE POLICY staff_function_open ON public.return_documents AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_due_dates;
CREATE POLICY staff_function_open ON public.return_due_dates AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_edit_requests;
CREATE POLICY staff_function_open ON public.return_edit_requests AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_filing_evidence;
CREATE POLICY staff_function_open ON public.return_filing_evidence AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_filing_extensions;
CREATE POLICY staff_function_open ON public.return_filing_extensions AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_filing_form_requirements;
CREATE POLICY staff_function_open ON public.return_filing_form_requirements AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_filing_requests;
CREATE POLICY staff_function_open ON public.return_filing_requests AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_filing_validation_results;
CREATE POLICY staff_function_open ON public.return_filing_validation_results AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_filing_versions;
CREATE POLICY staff_function_open ON public.return_filing_versions AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_filings;
CREATE POLICY staff_function_open ON public.return_filings AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_form_data;
CREATE POLICY staff_function_open ON public.return_form_data AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_metric_values;
CREATE POLICY staff_function_open ON public.return_metric_values AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_notifications_log;
CREATE POLICY staff_function_open ON public.return_notifications_log AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_overdue_events;
CREATE POLICY staff_function_open ON public.return_overdue_events AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_requests;
CREATE POLICY staff_function_open ON public.return_requests AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_template_downloads;
CREATE POLICY staff_function_open ON public.return_template_downloads AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_threshold_breach_acknowledgements;
CREATE POLICY staff_function_open ON public.return_threshold_breach_acknowledgements AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_threshold_breaches;
CREATE POLICY staff_function_open ON public.return_threshold_breaches AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management','prudential_supervision']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management','prudential_supervision'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_upload_attempts;
CREATE POLICY staff_function_open ON public.return_upload_attempts AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_upload_imports;
CREATE POLICY staff_function_open ON public.return_upload_imports AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.return_validation_run_log;
CREATE POLICY staff_function_open ON public.return_validation_run_log AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.returns_filed;
CREATE POLICY staff_function_open ON public.returns_filed AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['returns_management']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['returns_management'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_assessment;
CREATE POLICY staff_function_open ON public.supervisory_assessment AS RESTRICTIVE FOR ALL TO authenticated USING(upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['market_conduct']))) OR (upper(COALESCE(domain_code,'PRUDENTIAL')) NOT IN ('AML_CFT','AML','CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['prudential_supervision','inspection_management'])))) WITH CHECK(upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['market_conduct']))) OR (upper(COALESCE(domain_code,'PRUDENTIAL')) NOT IN ('AML_CFT','AML','CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['prudential_supervision','inspection_management']))));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_assessment_approval_decision;
CREATE POLICY staff_function_open ON public.supervisory_assessment_approval_decision AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_assessment_assignment;
CREATE POLICY staff_function_open ON public.supervisory_assessment_assignment AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_assessment_calculation;
CREATE POLICY staff_function_open ON public.supervisory_assessment_calculation AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_assessment_calculation_history;
CREATE POLICY staff_function_open ON public.supervisory_assessment_calculation_history AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_assessment_calculation_override;
CREATE POLICY staff_function_open ON public.supervisory_assessment_calculation_override AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_assessment_calculation_run;
CREATE POLICY staff_function_open ON public.supervisory_assessment_calculation_run AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_assessment_dimension;
CREATE POLICY staff_function_open ON public.supervisory_assessment_dimension AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_assessment_dimension_evidence;
CREATE POLICY staff_function_open ON public.supervisory_assessment_dimension_evidence AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_assessment_event;
CREATE POLICY staff_function_open ON public.supervisory_assessment_event AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_assessment_evidence_basis;
CREATE POLICY staff_function_open ON public.supervisory_assessment_evidence_basis AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_assessment_evidence_exception;
CREATE POLICY staff_function_open ON public.supervisory_assessment_evidence_exception AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_assessment_fact;
CREATE POLICY staff_function_open ON public.supervisory_assessment_fact AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_assessment_question_evidence;
CREATE POLICY staff_function_open ON public.supervisory_assessment_question_evidence AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_assessment_question_plan;
CREATE POLICY staff_function_open ON public.supervisory_assessment_question_plan AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_assessment_question_plan_override;
CREATE POLICY staff_function_open ON public.supervisory_assessment_question_plan_override AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_assessment_question_response;
CREATE POLICY staff_function_open ON public.supervisory_assessment_question_response AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_assessment_review_challenge;
CREATE POLICY staff_function_open ON public.supervisory_assessment_review_challenge AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_assessment_review_round;
CREATE POLICY staff_function_open ON public.supervisory_assessment_review_round AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_assessment_risk_publication;
CREATE POLICY staff_function_open ON public.supervisory_assessment_risk_publication AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_assessment_signal;
CREATE POLICY staff_function_open ON public.supervisory_assessment_signal AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_attention;
CREATE POLICY staff_function_open ON public.supervisory_attention AS RESTRICTIVE FOR ALL TO authenticated USING(upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['market_conduct']))) OR (upper(COALESCE(domain_code,'PRUDENTIAL')) NOT IN ('AML_CFT','AML','CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['prudential_supervision','inspection_management'])))) WITH CHECK(upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['market_conduct']))) OR (upper(COALESCE(domain_code,'PRUDENTIAL')) NOT IN ('AML_CFT','AML','CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['prudential_supervision','inspection_management']))));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_attention_origin;
CREATE POLICY staff_function_open ON public.supervisory_attention_origin AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_calculation_event;
CREATE POLICY staff_function_open ON public.supervisory_calculation_event AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_consequence_decision;
CREATE POLICY staff_function_open ON public.supervisory_consequence_decision AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_detector_run;
CREATE POLICY staff_function_open ON public.supervisory_detector_run AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_domain_perimeter;
CREATE POLICY staff_function_open ON public.supervisory_domain_perimeter AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_finding;
CREATE POLICY staff_function_open ON public.supervisory_finding AS RESTRICTIVE FOR ALL TO authenticated USING(upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['market_conduct']))) OR (upper(COALESCE(domain_code,'PRUDENTIAL')) NOT IN ('AML_CFT','AML','CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['prudential_supervision','inspection_management'])))) WITH CHECK(upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['market_conduct']))) OR (upper(COALESCE(domain_code,'PRUDENTIAL')) NOT IN ('AML_CFT','AML','CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['prudential_supervision','inspection_management']))));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_finding_event;
CREATE POLICY staff_function_open ON public.supervisory_finding_event AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_intervention;
CREATE POLICY staff_function_open ON public.supervisory_intervention AS RESTRICTIVE FOR ALL TO authenticated USING(upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['market_conduct']))) OR (upper(COALESCE(domain_code,'PRUDENTIAL')) NOT IN ('AML_CFT','AML','CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['prudential_supervision','inspection_management'])))) WITH CHECK(upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['market_conduct']))) OR (upper(COALESCE(domain_code,'PRUDENTIAL')) NOT IN ('AML_CFT','AML','CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['prudential_supervision','inspection_management']))));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_plan;
CREATE POLICY staff_function_open ON public.supervisory_plan AS RESTRICTIVE FOR ALL TO authenticated USING(upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['market_conduct']))) OR (upper(COALESCE(domain_code,'PRUDENTIAL')) NOT IN ('AML_CFT','AML','CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['prudential_supervision','inspection_management'])))) WITH CHECK(upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['market_conduct']))) OR (upper(COALESCE(domain_code,'PRUDENTIAL')) NOT IN ('AML_CFT','AML','CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['prudential_supervision','inspection_management']))));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_plan_assessment;
CREATE POLICY staff_function_open ON public.supervisory_plan_assessment AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_reassessment_requirement;
CREATE POLICY staff_function_open ON public.supervisory_reassessment_requirement AS RESTRICTIVE FOR ALL TO authenticated USING(upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['market_conduct']))) OR (upper(COALESCE(domain_code,'PRUDENTIAL')) NOT IN ('AML_CFT','AML','CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['prudential_supervision','inspection_management'])))) WITH CHECK(upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['market_conduct']))) OR (upper(COALESCE(domain_code,'PRUDENTIAL')) NOT IN ('AML_CFT','AML','CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['prudential_supervision','inspection_management']))));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_remediation_action;
CREATE POLICY staff_function_open ON public.supervisory_remediation_action AS RESTRICTIVE FOR ALL TO authenticated USING(upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['market_conduct']))) OR (upper(COALESCE(domain_code,'PRUDENTIAL')) NOT IN ('AML_CFT','AML','CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['prudential_supervision','inspection_management'])))) WITH CHECK(upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['market_conduct']))) OR (upper(COALESCE(domain_code,'PRUDENTIAL')) NOT IN ('AML_CFT','AML','CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['prudential_supervision','inspection_management']))));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_remediation_event;
CREATE POLICY staff_function_open ON public.supervisory_remediation_event AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_remediation_validation;
CREATE POLICY staff_function_open ON public.supervisory_remediation_validation AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_residual_acceptance;
CREATE POLICY staff_function_open ON public.supervisory_residual_acceptance AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_risk_monitoring_decision;
CREATE POLICY staff_function_open ON public.supervisory_risk_monitoring_decision AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine'])));
DROP POLICY IF EXISTS staff_function_open ON public.supervisory_signal;
CREATE POLICY staff_function_open ON public.supervisory_signal AS RESTRICTIVE FOR ALL TO authenticated USING(upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['market_conduct']))) OR (upper(COALESCE(domain_code,'PRUDENTIAL')) NOT IN ('AML_CFT','AML','CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['prudential_supervision','inspection_management'])))) WITH CHECK(upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['market_conduct']))) OR (upper(COALESCE(domain_code,'PRUDENTIAL')) NOT IN ('AML_CFT','AML','CONDUCT','MARKET_CONDUCT') AND (SELECT public.staff_modules_open(ARRAY['prudential_supervision','inspection_management']))));
DROP POLICY IF EXISTS staff_function_open ON public.thematic_review_actions;
CREATE POLICY staff_function_open ON public.thematic_review_actions AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.thematic_review_entities;
CREATE POLICY staff_function_open ON public.thematic_review_entities AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.thematic_review_evidence;
CREATE POLICY staff_function_open ON public.thematic_review_evidence AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.thematic_review_findings;
CREATE POLICY staff_function_open ON public.thematic_review_findings AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.thematic_review_letters;
CREATE POLICY staff_function_open ON public.thematic_review_letters AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.thematic_review_reports;
CREATE POLICY staff_function_open ON public.thematic_review_reports AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.thematic_review_status_history;
CREATE POLICY staff_function_open ON public.thematic_review_status_history AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));
DROP POLICY IF EXISTS staff_function_open ON public.thematic_reviews;
CREATE POLICY staff_function_open ON public.thematic_reviews AS RESTRICTIVE FOR ALL TO authenticated USING((SELECT public.staff_modules_open(ARRAY['market_conduct']))) WITH CHECK((SELECT public.staff_modules_open(ARRAY['market_conduct'])));

CREATE POLICY staff_responsibility_read ON public.application_rfis AS RESTRICTIVE FOR SELECT TO authenticated USING(application_id IS NULL OR public.application_within_responsibility(auth.uid(),application_id));

CREATE POLICY staff_responsibility_read ON public.payments AS RESTRICTIVE FOR SELECT TO authenticated USING(application_id IS NULL OR public.application_within_responsibility(auth.uid(),application_id));

CREATE POLICY staff_responsibility_read ON public.fee_assessments AS RESTRICTIVE FOR SELECT TO authenticated USING(application_id IS NULL OR public.application_within_responsibility(auth.uid(),application_id));

CREATE POLICY staff_responsibility_read ON public.fee_components AS RESTRICTIVE FOR SELECT TO authenticated USING(application_id IS NULL OR public.application_within_responsibility(auth.uid(),application_id));

CREATE POLICY staff_responsibility_read ON public.fee_ledger_entries AS RESTRICTIVE FOR SELECT TO authenticated USING(application_id IS NULL OR public.application_within_responsibility(auth.uid(),application_id));

CREATE POLICY staff_responsibility_read ON public.decision_artifacts AS RESTRICTIVE FOR SELECT TO authenticated USING(application_id IS NULL OR public.application_within_responsibility(auth.uid(),application_id));

CREATE POLICY staff_responsibility_read ON public.post_license_fp_subject_links AS RESTRICTIVE FOR SELECT TO authenticated USING(application_id IS NULL OR public.application_within_responsibility(auth.uid(),application_id));

INSERT INTO public.staff_function_routine(routine,modules) VALUES
('admin_set_license_lifecycle_config_active',ARRAY['license_management']),
('admin_upsert_license_lifecycle_config',ARRAY['license_management']),
('aml_assessment_detail_save',ARRAY['aml_supervision','prudential_supervision','supervisory_spine']),
('archive_prudential_ratio',ARRAY['prudential_supervision']),
('archive_prudential_threshold',ARRAY['prudential_supervision']),
('archive_validation_rule',ARRAY['prudential_supervision','returns_management']),
('assign_complaint',ARRAY['complaint_management']),
('check_decision_gates',ARRAY['application_management']),
('clone_validation_rule',ARRAY['prudential_supervision','returns_management']),
('close_application',ARRAY['application_management']),
('close_complaint',ARRAY['complaint_management']),
('complaint_blockers',ARRAY['complaint_management']),
('complaint_case',ARRAY['complaint_management']),
('complaint_intake_persist_structured',ARRAY['complaint_management']),
('complaint_intake_queue',ARRAY['complaint_management']),
('complaint_intake_queue_counts',ARRAY['complaint_management']),
('complaint_investigation_gate',ARRAY['complaint_management']),
('complaint_record_closure_review',ARRAY['complaint_management']),
('complaint_rfi_approve',ARRAY['complaint_management']),
('complaint_rfi_cancel',ARRAY['complaint_management']),
('complaint_rfi_close',ARRAY['complaint_management']),
('complaint_rfi_reject',ARRAY['complaint_management']),
('complaint_rfi_return_item',ARRAY['complaint_management']),
('complaint_rfi_submit_for_approval',ARRAY['complaint_management']),
('complaint_rfi_update_draft',ARRAY['complaint_management']),
('complaint_task_create',ARRAY['complaint_management']),
('complaint_task_set_status',ARRAY['complaint_management']),
('complaint_triage_gate_ok',ARRAY['complaint_management']),
('complaint_triage_inputs',ARRAY['complaint_management']),
('complaint_triage_record_evaluation',ARRAY['complaint_management']),
('conduct_360_snapshot',ARRAY['market_conduct']),
('conduct_action_available_actions',ARRAY['market_conduct']),
('conduct_action_case',ARRAY['market_conduct']),
('conduct_action_close',ARRAY['market_conduct']),
('conduct_action_issue',ARRAY['market_conduct']),
('conduct_action_register',ARRAY['market_conduct']),
('conduct_action_register_counts',ARRAY['market_conduct']),
('conduct_action_step',ARRAY['market_conduct']),
('conduct_ai_insight_review',ARRAY['market_conduct']),
('conduct_alert_acknowledge',ARRAY['market_conduct']),
('conduct_alert_close',ARRAY['market_conduct']),
('conduct_alert_dispose',ARRAY['market_conduct']),
('conduct_alert_promote_to_investigation',ARRAY['market_conduct']),
('conduct_alert_register',ARRAY['market_conduct']),
('conduct_alert_register_counts',ARRAY['market_conduct']),
('conduct_amend_interview',ARRAY['market_conduct_investigation']),
('conduct_attention_create',ARRAY['market_conduct']),
('conduct_attention_register',ARRAY['market_conduct']),
('conduct_closure_link_enforcement',ARRAY['market_conduct_investigation']),
('conduct_closure_submit',ARRAY['market_conduct_investigation']),
('conduct_closure_upsert_draft',ARRAY['market_conduct_investigation']),
('conduct_cluster_detail',ARRAY['market_conduct']),
('conduct_cluster_register',ARRAY['market_conduct']),
('conduct_cross_entity_compare',ARRAY['market_conduct']),
('conduct_cross_entity_snapshot',ARRAY['market_conduct']),
('conduct_emerging_risk_create',ARRAY['market_conduct']),
('conduct_entity_planning_links',ARRAY['market_conduct']),
('conduct_evidence_pack_export_log',ARRAY['market_conduct']),
('conduct_evidence_pack_generate',ARRAY['market_conduct']),
('conduct_evidence_pack_list',ARRAY['market_conduct']),
('conduct_evidence_pack_read',ARRAY['market_conduct']),
('conduct_evidence_set_restriction',ARRAY['market_conduct_investigation']),
('conduct_evidence_upload',ARRAY['market_conduct_investigation']),
('conduct_finalise_interview',ARRAY['market_conduct_investigation']),
('conduct_finding_available_actions',ARRAY['market_conduct']),
('conduct_finding_case',ARRAY['market_conduct']),
('conduct_finding_raise',ARRAY['market_conduct']),
('conduct_finding_register',ARRAY['market_conduct']),
('conduct_finding_register_counts',ARRAY['market_conduct']),
('conduct_finding_step',ARRAY['market_conduct']),
('conduct_intel_theme_snapshot',ARRAY['market_conduct']),
('conduct_intervention_propose',ARRAY['market_conduct']),
('conduct_investigation_available_actions',ARRAY['market_conduct','market_conduct_investigation']),
('conduct_investigation_case',ARRAY['market_conduct','market_conduct_investigation']),
('conduct_investigation_open',ARRAY['market_conduct']),
('conduct_investigation_step',ARRAY['market_conduct','market_conduct_investigation']),
('conduct_investigation_update',ARRAY['market_conduct']),
('conduct_mi_dashboard',ARRAY['market_conduct']),
('conduct_mi_drilldown',ARRAY['market_conduct']),
('conduct_mi_entity_coverage',ARRAY['market_conduct']),
('conduct_mi_outcome_reporting',ARRAY['market_conduct']),
('conduct_mi_period_compare',ARRAY['market_conduct']),
('conduct_mi_risk_reporting',ARRAY['market_conduct']),
('conduct_mi_sector_coverage',ARRAY['market_conduct']),
('conduct_monitoring_directive_upsert',ARRAY['market_conduct_investigation']),
('conduct_monitoring_review_record',ARRAY['market_conduct_investigation']),
('conduct_overview',ARRAY['market_conduct']),
('conduct_plan_create',ARRAY['market_conduct']),
('conduct_planning_coverage',ARRAY['market_conduct']),
('conduct_planning_scope',ARRAY['market_conduct']),
('conduct_priority_compute',ARRAY['market_conduct']),
('conduct_priority_register',ARRAY['market_conduct']),
('conduct_reporting_ai_context',ARRAY['market_conduct']),
('conduct_reporting_narratives_list',ARRAY['market_conduct']),
('conduct_signal_create',ARRAY['market_conduct']),
('conduct_triage_rule_publish_version',ARRAY['market_conduct']),
('configure_application_form',ARRAY['application_management']),
('confirm_complaint_duplicate',ARRAY['complaint_management']),
('create_application_draft',ARRAY['application_management']),
('detect_complaint_duplicates',ARRAY['complaint_management']),
('enforcement_action_create',ARRAY['enforcement_management']),
('enforcement_action_delete',ARRAY['enforcement_management']),
('enforcement_action_update',ARRAY['enforcement_management']),
('enforcement_case_action',ARRAY['enforcement_management']),
('enforcement_obligation_add',ARRAY['enforcement_management']),
('enforcement_obligation_set_status',ARRAY['enforcement_management']),
('enforcement_penalty_currency_override',ARRAY['enforcement_management']),
('enforcement_publication_action',ARRAY['enforcement_management']),
('enforcement_referral_create',ARRAY['enforcement_management']),
('entity_onboarding_activity',ARRAY['onboarding']),
('escalate_application',ARRAY['application_management']),
('escalate_complaint_to_enforcement',ARRAY['complaint_management']),
('evaluate_stress_indicators_for_filing',ARRAY['prudential_supervision']),
('examination_action_allowed',ARRAY['prudential_supervision']),
('examination_create',ARRAY['prudential_supervision']),
('examination_create_from_plan',ARRAY['prudential_supervision','supervisory_spine']),
('examination_create_remediation_action',ARRAY['prudential_supervision']),
('examination_data_request_issue',ARRAY['aml_supervision','market_conduct','prudential_supervision']),
('examination_data_request_receive',ARRAY['aml_supervision','market_conduct','prudential_supervision']),
('examination_data_request_save',ARRAY['aml_supervision','market_conduct','prudential_supervision']),
('examination_eligible_leads',ARRAY['prudential_supervision','supervisory_spine']),
('examination_execution_require',ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']),
('examination_lead_eligible',ARRAY['prudential_supervision']),
('examination_link_origin',ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']),
('examination_open_corrective_action_count',ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision']),
('examination_report_signoff',ARRAY['prudential_supervision']),
('examination_review_information',ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision']),
('examination_scope_area_amend',ARRAY['aml_supervision','inspection_management','prudential_supervision','supervisory_spine']),
('examination_scope_from_assessment',ARRAY['aml_supervision','inspection_management','prudential_supervision','supervisory_spine']),
('examination_signoff_workpaper',ARRAY['prudential_supervision']),
('examination_team_candidates',ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision']),
('examination_team_member_add',ARRAY['prudential_supervision']),
('examination_team_member_end',ARRAY['prudential_supervision']),
('examination_team_member_update',ARRAY['prudential_supervision']),
('examination_transition_stage',ARRAY['inspection_management','prudential_supervision','supervisory_spine']),
('examination_update',ARRAY['prudential_supervision']),
('examination_workpaper_return',ARRAY['aml_supervision','market_conduct','prudential_supervision']),
('examination_workpaper_save',ARRAY['aml_supervision','market_conduct','prudential_supervision']),
('examination_workpaper_submit_review',ARRAY['aml_supervision','market_conduct','prudential_supervision']),
('execute_complaint_workflow_action',ARRAY['complaint_management']),
('finalize_complaint_with_attachments',ARRAY['complaint_management']),
('financial_group_ownership_reference',ARRAY['prudential_supervision']),
('fp_appeal_assign_committee',ARRAY['fit_and_proper']),
('fp_appeal_decide',ARRAY['fit_and_proper']),
('fp_appeal_file',ARRAY['fit_and_proper']),
('fp_appeal_start_review',ARRAY['fit_and_proper']),
('fp_appeal_withdraw',ARRAY['fit_and_proper']),
('fp_application_search',ARRAY['application_management','fit_and_proper_initiation']),
('fp_assessment_assign_committee',ARRAY['fit_and_proper_committee']),
('fp_assessment_case',ARRAY['fit_and_proper']),
('fp_assessment_initiate',ARRAY['fit_and_proper_initiation']),
('fp_assessment_initiate_for_application',ARRAY['application_management','fit_and_proper_initiation']),
('fp_assessment_save_pq',ARRAY['fit_and_proper']),
('fp_assessment_set_status',ARRAY['fit_and_proper']),
('fp_committee_cast_vote',ARRAY['fit_and_proper_committee']),
('fp_committee_create',ARRAY['fit_and_proper_committee']),
('fp_committee_eligible_members',ARRAY['fit_and_proper_committee']),
('fp_committee_member_add',ARRAY['fit_and_proper_committee']),
('fp_committee_member_remove',ARRAY['fit_and_proper_committee']),
('fp_committee_member_set_active',ARRAY['fit_and_proper_committee']),
('fp_committee_member_set_weight',ARRAY['fit_and_proper_committee']),
('fp_committee_recuse',ARRAY['fit_and_proper_committee']),
('fp_committee_set_casting_vote',ARRAY['fit_and_proper_committee']),
('fp_committee_update',ARRAY['fit_and_proper_committee']),
('fp_condition_create',ARRAY['fit_and_proper_conditions']),
('fp_condition_evidence_review',ARRAY['fit_and_proper_conditions']),
('fp_condition_evidence_submit',ARRAY['fit_and_proper']),
('fp_condition_record_reminder',ARRAY['fit_and_proper_conditions']),
('fp_condition_set_status',ARRAY['fit_and_proper_conditions']),
('fp_declaration_invitation_create',ARRAY['fit_and_proper']),
('fp_declaration_invitation_resend',ARRAY['fit_and_proper']),
('fp_determination_record',ARRAY['fit_and_proper','fit_and_proper_determinations']),
('fp_entity_fp_summary',ARRAY['fit_and_proper']),
('fp_finding_assign',ARRAY['fit_and_proper_screening']),
('fp_finding_disposition',ARRAY['fit_and_proper_screening']),
('fp_finding_escalate',ARRAY['fit_and_proper_screening']),
('fp_finding_save_note',ARRAY['fit_and_proper_screening']),
('fp_finding_set_evidence',ARRAY['fit_and_proper']),
('fp_finding_set_false_positive',ARRAY['fit_and_proper_screening']),
('fp_individual_create',ARRAY['fit_and_proper']),
('fp_individual_set_directory_status',ARRAY['fit_and_proper']),
('fp_individual_update',ARRAY['fit_and_proper']),
('fp_link_person_manual',ARRAY['fit_and_proper']),
('fp_link_persons_deterministic',ARRAY['fit_and_proper']),
('fp_monitoring_event_acknowledge',ARRAY['fit_and_proper_monitoring']),
('fp_monitoring_event_raise',ARRAY['fit_and_proper_monitoring']),
('fp_record_committee_decision',ARRAY['fit_and_proper']),
('fp_request_pq_amendment',ARRAY['fit_and_proper']),
('fp_role_create',ARRAY['fit_and_proper']),
('fp_role_end',ARRAY['fit_and_proper']),
('fp_role_set_reassessment_cycle',ARRAY['fit_and_proper']),
('fp_screening_config_save',ARRAY['fit_and_proper']),
('fp_screening_config_set_active',ARRAY['fit_and_proper','fit_and_proper_screening']),
('fp_screening_run_cancel',ARRAY['fit_and_proper','fit_and_proper_screening']),
('get_complaint_available_actions',ARRAY['complaint_management']),
('get_complaint_tracking',ARRAY['complaint_management']),
('get_return_revisions',ARRAY['returns_management']),
('group_consolidated_recompute',ARRAY['prudential_supervision']),
('issue_decision_artifact',ARRAY['application_management','license_management']),
('legacy_return_can_file',ARRAY['returns_management']),
('legacy_return_create',ARRAY['returns_management']),
('legacy_return_delete_draft',ARRAY['returns_management']),
('legacy_return_save_draft',ARRAY['returns_management']),
('legacy_return_submit',ARRAY['returns_management']),
('license_adverse_matter_case',ARRAY['license_management']),
('license_adverse_matters',ARRAY['license_management']),
('license_case',ARRAY['license_management']),
('license_condition_create',ARRAY['license_management']),
('license_condition_delete',ARRAY['license_management']),
('license_condition_review',ARRAY['license_management']),
('license_condition_set_status',ARRAY['license_management']),
('license_condition_submit_evidence',ARRAY['license_management']),
('license_decision_appeal_operation',ARRAY['license_management']),
('license_fee_operation',ARRAY['license_management']),
('license_lifecycle_action',ARRAY['license_management']),
('license_lifecycle_available_actions',ARRAY['license_management']),
('license_lifecycle_step',ARRAY['license_management']),
('license_lifecycle_work_queue',ARRAY['license_management']),
('license_register_page',ARRAY['license_management']),
('license_variation_operation',ARRAY['license_management']),
('license_verification_operation',ARRAY['license_management']),
('licensee_group_membership',ARRAY['prudential_supervision']),
('licensing_audit_record_determination',ARRAY['license_management']),
('licensing_audit_record_risk_profile',ARRAY['license_management']),
('link_complaint_licensee',ARRAY['complaint_management']),
('list_fp_assessments',ARRAY['fit_and_proper']),
('manual_escalate_complaint',ARRAY['complaint_management']),
('onboarding_identification_activity',ARRAY['onboarding']),
('onboarding_identification_activity_counts',ARRAY['onboarding']),
('onboarding_overview',ARRAY['onboarding']),
('onboarding_user_journey_events',ARRAY['onboarding']),
('payment_incident_record',ARRAY['prudential_supervision']),
('payment_incident_resolve',ARRAY['prudential_supervision']),
('payment_retail_volume_record',ARRAY['prudential_supervision']),
('pfmi_approve_assessment',ARRAY['prudential_supervision']),
('pfmi_complete_assessment',ARRAY['prudential_supervision']),
('pfmi_return_assessment',ARRAY['prudential_supervision']),
('pfmi_save_principle',ARRAY['prudential_supervision']),
('pfmi_start_assessment',ARRAY['prudential_supervision']),
('post_license_fp_overview',ARRAY['application_management','fit_and_proper']),
('prudential_action_monitor',ARRAY['prudential_supervision']),
('prudential_assessment_component_save',ARRAY['prudential_supervision']),
('prudential_canonical_detect',ARRAY['prudential_supervision']),
('prudential_dashboard_metrics',ARRAY['prudential_supervision']),
('prudential_ewi_acknowledge',ARRAY['prudential_supervision']),
('prudential_ewi_evaluate',ARRAY['prudential_supervision']),
('prudential_feed_log_record',ARRAY['prudential_supervision']),
('prudential_group_consolidated',ARRAY['prudential_supervision']),
('prudential_ratio_delete',ARRAY['prudential_supervision']),
('prudential_ratio_save',ARRAY['prudential_supervision']),
('prudential_risk_of_record_history',ARRAY['prudential_supervision']),
('prudential_sector_risk',ARRAY['prudential_supervision']),
('prudential_stress_event_acknowledgers',ARRAY['prudential_supervision']),
('prudential_stress_indicator_delete',ARRAY['prudential_supervision']),
('prudential_stress_indicator_save',ARRAY['prudential_supervision']),
('prudential_stress_run_get',ARRAY['prudential_supervision']),
('prudential_stress_run_return_options',ARRAY['prudential_supervision']),
('prudential_stress_run_verify',ARRAY['prudential_supervision']),
('prudential_stress_scenario_decide',ARRAY['prudential_supervision']),
('prudential_stress_scenario_retire',ARRAY['prudential_supervision']),
('prudential_stress_scenario_run',ARRAY['prudential_supervision']),
('prudential_stress_scenario_runs_list',ARRAY['prudential_supervision']),
('prudential_stress_scenario_save',ARRAY['prudential_supervision']),
('prudential_stress_scenario_submit',ARRAY['prudential_supervision']),
('prudential_stress_scenarios_for_entity',ARRAY['prudential_supervision']),
('prudential_stress_scenarios_list',ARRAY['prudential_supervision']),
('prudential_stress_shockable_metrics',ARRAY['prudential_supervision']),
('prudential_taxonomy_save',ARRAY['prudential_supervision']),
('prudential_threshold_delete',ARRAY['prudential_supervision']),
('prudential_threshold_save',ARRAY['prudential_supervision']),
('prudential_visible_entities',ARRAY['prudential_supervision']),
('prudential_work_queue',ARRAY['inspection_management','prudential_supervision']),
('publish_prudential_ratio',ARRAY['prudential_supervision']),
('publish_prudential_threshold',ARRAY['prudential_supervision']),
('publish_validation_rule',ARRAY['prudential_supervision','returns_management']),
('reconcile_stale_ai_assessments',ARRAY['application_management']),
('record_entity_risk_rating',ARRAY['prudential_supervision']),
('record_sufficiency_determination',ARRAY['application_management']),
('refer_conduct_signal_to_investigation',ARRAY['market_conduct']),
('registration_journey_register',ARRAY['onboarding']),
('reject_return',ARRAY['returns_management']),
('resolve_complaint',ARRAY['complaint_management']),
('resolve_complaint_entity_context',ARRAY['complaint_management']),
('restore_prudential_ratio',ARRAY['prudential_supervision']),
('restore_prudential_threshold',ARRAY['prudential_supervision']),
('restore_validation_rule',ARRAY['prudential_supervision','returns_management']),
('retry_complaint_triage',ARRAY['complaint_management']),
('returns_assign_filing',ARRAY['returns_management']),
('returns_attach_evidence',ARRAY['returns_management']),
('returns_bind_form_field_metric',ARRAY['returns_management']),
('returns_entity_calendar',ARRAY['returns_management']),
('returns_filing_detail',ARRAY['returns_management']),
('returns_filing_metrics_display',ARRAY['returns_management']),
('returns_filing_queue',ARRAY['returns_management']),
('returns_filing_queue_counts',ARRAY['returns_management']),
('returns_filing_queue_v2',ARRAY['returns_management']),
('returns_filing_related_cases',ARRAY['returns_management']),
('returns_filing_workflow_state',ARRAY['returns_management']),
('returns_form_check_field_options',ARRAY['returns_management']),
('returns_form_template_options',ARRAY['returns_management']),
('returns_metric_series',ARRAY['returns_management']),
('returns_new_return_options',ARRAY['returns_management']),
('returns_request_amendment',ARRAY['returns_management']),
('returns_request_extension',ARRAY['returns_management']),
('returns_resolve_legacy_filing',ARRAY['returns_management']),
('returns_save_form_check',ARRAY['returns_management']),
('returns_set_form_check_active',ARRAY['returns_management']),
('returns_submit_filing',ARRAY['returns_management']),
('returns_validate_filing',ARRAY['returns_management']),
('returns_withdraw_evidence',ARRAY['returns_management']),
('review_prudential_action_response',ARRAY['prudential_supervision']),
('rollback_prudential_ratio',ARRAY['prudential_supervision']),
('rollback_prudential_threshold',ARRAY['prudential_supervision']),
('rollback_validation_rule',ARRAY['prudential_supervision','returns_management']),
('set_application_establishment_target',ARRAY['license_management']),
('set_application_fp_subject',ARRAY['application_management']),
('set_conduct_signal_disposition',ARRAY['market_conduct']),
('set_prudential_min_peers',ARRAY['prudential_supervision']),
('start_complaint_investigation',ARRAY['complaint_management']),
('start_registration_workflow',ARRAY['registration_management']),
('supervisory_annual_plan_create',ARRAY['prudential_supervision','supervisory_spine']),
('supervisory_assessment_approve',ARRAY['aml_supervision','prudential_supervision','supervisory_spine']),
('supervisory_assessment_assignment_candidates',ARRAY['prudential_supervision','supervisory_spine']),
('supervisory_assessment_calculate',ARRAY['prudential_supervision','supervisory_spine']),
('supervisory_assessment_challenge_raise',ARRAY['aml_supervision','prudential_supervision','supervisory_spine']),
('supervisory_assessment_challenge_resolve',ARRAY['aml_supervision','prudential_supervision','supervisory_spine']),
('supervisory_assessment_create',ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_assessment_dimension_upsert',ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_assessment_evidence_exception_decide',ARRAY['prudential_supervision','supervisory_spine']),
('supervisory_assessment_execution_require_edit',ARRAY['prudential_supervision','supervisory_spine']),
('supervisory_assessment_link_domain_record',ARRAY['aml_supervision','prudential_supervision','supervisory_spine']),
('supervisory_assessment_policy_basis',ARRAY['prudential_supervision','supervisory_spine']),
('supervisory_assessment_policy_trace',ARRAY['prudential_supervision','supervisory_spine']),
('supervisory_assessment_programme_options_for_entity',ARRAY['prudential_supervision','supervisory_spine']),
('supervisory_assessment_publish_risk_of_record',ARRAY['aml_supervision','prudential_supervision','supervisory_spine']),
('supervisory_assessment_question_plan_materialize',ARRAY['prudential_supervision','supervisory_spine']),
('supervisory_assessment_question_plan_override_apply',ARRAY['prudential_supervision','supervisory_spine']),
('supervisory_assessment_question_upsert',ARRAY['prudential_supervision','supervisory_spine']),
('supervisory_assessment_reassign',ARRAY['prudential_supervision','supervisory_spine']),
('supervisory_assessment_review_reject',ARRAY['aml_supervision','prudential_supervision','supervisory_spine']),
('supervisory_assessment_review_return',ARRAY['aml_supervision','prudential_supervision','supervisory_spine']),
('supervisory_assessment_submit_for_review',ARRAY['aml_supervision','prudential_supervision','supervisory_spine']),
('supervisory_assessment_transition',ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_attention_confirm_priority',ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_attention_open',ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_breach_issue_enforcement',ARRAY['enforcement_management','prudential_supervision']),
('supervisory_consequence_record',ARRAY['aml_supervision','enforcement_management','inspection_management','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_consequence_response_policy_view',ARRAY['prudential_supervision','supervisory_spine']),
('supervisory_consequence_view',ARRAY['aml_supervision','enforcement_management','prudential_supervision','supervisory_spine']),
('supervisory_consequence_withdraw',ARRAY['aml_supervision','prudential_supervision','supervisory_spine']),
('supervisory_detect_run',ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_detection_health',ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_entity_risk_as_of',ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_entity_risk_history',ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_examination_open',ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_finding_create',ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_finding_lifecycle',ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_finding_owner_candidates',ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_finding_response',ARRAY['aml_supervision','inspection_management','prudential_supervision','supervisory_spine']),
('supervisory_finding_update',ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_intervention_decide',ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_intervention_execution_capabilities',ARRAY['prudential_supervision','supervisory_spine']),
('supervisory_intervention_link_activity',ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_intervention_open',ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_monitoring_action_capabilities',ARRAY['aml_supervision','enforcement_management','inspection_management','license_management','market_conduct','prudential_supervision','returns_management','supervisory_spine']),
('supervisory_monitoring_provenance',ARRAY['aml_supervision','enforcement_management','inspection_management','license_management','market_conduct','prudential_supervision','returns_management','supervisory_spine']),
('supervisory_monitoring_raise_attention',ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_monitoring_require_reassessment',ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_outcome_evaluate',ARRAY['aml_supervision','prudential_supervision','supervisory_spine']),
('supervisory_outcome_followup',ARRAY['prudential_supervision','supervisory_spine']),
('supervisory_outcome_review',ARRAY['aml_supervision','prudential_supervision','supervisory_spine']),
('supervisory_outcome_view',ARRAY['aml_supervision','prudential_supervision','supervisory_spine']),
('supervisory_plan_activity_set_status',ARRAY['prudential_supervision','supervisory_spine']),
('supervisory_plan_change_decide',ARRAY['prudential_supervision','supervisory_spine']),
('supervisory_plan_change_request',ARRAY['prudential_supervision','supervisory_spine']),
('supervisory_plan_eligible_officers',ARRAY['prudential_supervision','supervisory_spine']),
('supervisory_plan_item_save',ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_plan_lifecycle',ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_plan_officer_eligible',ARRAY['prudential_supervision','supervisory_spine']),
('supervisory_plan_open',ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_reassessment_require',ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_remediation_escalate',ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_remediation_open',ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_remediation_transition',ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_remediation_validate',ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_residual_acceptance_record',ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_response_sla_complete',ARRAY['aml_supervision','prudential_supervision','supervisory_spine']),
('supervisory_response_sla_pause',ARRAY['aml_supervision','prudential_supervision','supervisory_spine']),
('supervisory_response_sla_view',ARRAY['aml_supervision','prudential_supervision','supervisory_spine']),
('supervisory_risk_monitoring_require_reassessment',ARRAY['aml_supervision','inspection_management','market_conduct','prudential_supervision','supervisory_spine']),
('supervisory_risk_monitoring_reschedule',ARRAY['prudential_supervision','supervisory_spine']),
('supervisory_risk_monitoring_view',ARRAY['aml_supervision','prudential_supervision','supervisory_spine']),
('supervisory_signal_record',ARRAY['aml_supervision','market_conduct','prudential_supervision','supervisory_spine']),
('thematic_action_extend_due_date',ARRAY['market_conduct']),
('thematic_action_record_verification',ARRAY['market_conduct']),
('thematic_action_set_follow_up',ARRAY['market_conduct']),
('thematic_report_submit_for_approval',ARRAY['market_conduct']),
('thematic_report_upsert_draft',ARRAY['market_conduct']),
('thematic_review_request_closure',ARRAY['market_conduct']),
('transition_complaint_status',ARRAY['complaint_management']),
('twinpeaks_raise_disagreement',ARRAY['coordination']),
('twinpeaks_record_clearance',ARRAY['coordination']),
('twinpeaks_resolve_disagreement',ARRAY['coordination']),
('update_complaint_severity',ARRAY['complaint_management']),
('withdraw_application',ARRAY['application_management'])
ON CONFLICT (routine) DO UPDATE SET modules=EXCLUDED.modules;
