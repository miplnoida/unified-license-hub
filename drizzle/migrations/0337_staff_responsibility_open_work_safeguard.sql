-- Open work is never left without someone able to open and reassign it when a responsibility is removed,
-- ended, narrowed or given an end date - whichever operation does it. Nothing is transferred automatically.

CREATE OR REPLACE FUNCTION public.application_responsibility_scope(_application_id uuid, OUT regulator_id uuid, OUT sector_id uuid, OUT sub_sector_id uuid, OUT entity_id uuid) LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
  SELECT COALESCE(a.regulator_id,lic.regulator_id,(SELECT s.regulator_id FROM public.sectors s WHERE s.id=COALESCE(public.safe_uuid(a.data->>'sector_id'),lic.sector_id,l.sector_id))),
         COALESCE(public.safe_uuid(a.data->>'sector_id'),lic.sector_id,l.sector_id),
         COALESCE(public.safe_uuid(a.data->>'sub_sector_id'),lic.sub_sector_id,l.sub_sector_id),
         COALESCE(a.entity_id,l.id)
    FROM public.applications a LEFT JOIN public.licenses lic ON lic.application_id=a.id LEFT JOIN public.licensees l ON l.id=public.entity_for_license(lic.id)
   WHERE a.id=_application_id ORDER BY lic.created_at DESC NULLS LAST,lic.id LIMIT 1;
$$;

-- One rule for who may be given an application, used by the assignment command, the list it offers and the
-- continuity check. Existing roles decide the right; the responsibility decides the coverage.
CREATE OR REPLACE FUNCTION public.application_assignee_eligible(_user uuid,_application_id uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
  SELECT public.regulatory_staff_identity_ok(_user)
     AND (public.has_permission(_user,'application_management','edit') OR public.has_permission(_user,'application_management','workflow_action'))
     AND public.application_within_responsibility(_user,_application_id)
     AND (public.is_super_admin(_user) OR cardinality(public.sec_user_regulators(_user))=0
          OR COALESCE((SELECT x.regulator_id=ANY(public.sec_user_regulators(_user)) FROM public.application_responsibility_scope(_application_id) x WHERE x.regulator_id IS NOT NULL),true));
$$;
CREATE OR REPLACE FUNCTION public.application_eligible_assignees(_application_ids uuid[]) RETURNS TABLE(user_id uuid,full_name text,open_assigned integer) LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public AS $$
DECLARE v_id uuid;
BEGIN
 IF auth.uid() IS NULL OR NOT public.has_permission(auth.uid(),'application_management','edit') THEN RAISE EXCEPTION 'Application management authority required' USING ERRCODE='42501'; END IF;
 IF COALESCE(cardinality(_application_ids),0)=0 OR cardinality(_application_ids)>200 THEN RAISE EXCEPTION 'Select between 1 and 200 applications.' USING ERRCODE='22023'; END IF;
 FOREACH v_id IN ARRAY _application_ids LOOP
  IF NOT public.can_read_application(auth.uid(),v_id) THEN RAISE EXCEPTION 'Application is outside your responsibility.' USING ERRCODE='42501'; END IF;
 END LOOP;
 RETURN QUERY
  SELECT p.id,COALESCE(p.full_name,p.email),(SELECT count(*)::int FROM public.applications a WHERE a.assigned_to=p.id AND a.status NOT IN ('draft','approved','rejected','cancelled','withdrawn','closed'))
    FROM public.profiles p
   WHERE public.regulatory_staff_identity_ok(p.id)
     AND (public.has_permission(p.id,'application_management','edit') OR public.has_permission(p.id,'application_management','workflow_action'))
     AND NOT EXISTS(SELECT 1 FROM unnest(_application_ids) x WHERE NOT public.application_assignee_eligible(p.id,x))
   ORDER BY 3,2;
END $$;

-- Open applications whose assigned officer no longer covers them, for people who can reassign them.
CREATE OR REPLACE FUNCTION public.applications_needing_reassignment() RETURNS TABLE(application_id uuid,application_number text,assigned_to uuid,assigned_name text) LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public AS $$
BEGIN
 IF auth.uid() IS NULL OR NOT public.has_permission(auth.uid(),'application_management','edit') THEN RETURN; END IF;
 RETURN QUERY SELECT a.id,a.application_number::text,a.assigned_to,COALESCE(p.full_name,p.email,'Unknown') FROM public.applications a LEFT JOIN public.profiles p ON p.id=a.assigned_to
  WHERE a.assigned_to IS NOT NULL AND a.status NOT IN ('draft','approved','rejected','cancelled','withdrawn','closed')
    AND NOT public.application_assignee_eligible(a.assigned_to,a.id) AND public.can_read_application(auth.uid(),a.id)
  ORDER BY a.created_at LIMIT 200;
END $$;

-- Open items inside one covered area. Applications, registrations and complaints count whether or not they are
-- assigned; other work counts when it is this person's.
CREATE OR REPLACE FUNCTION public.staff_responsibility_open_work(_user uuid,_function_id uuid,_regulator_id uuid,_kind text,_sector_id uuid,_sub_sector_id uuid,_entity_id uuid)
RETURNS TABLE(work_type text,record_id uuid,reference text,assigned boolean,regulator_id uuid,sector_id uuid,sub_sector_id uuid,entity_id uuid) LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public AS $$
DECLARE k text:=(SELECT key FROM public.regulatory_functions WHERE id=_function_id);
BEGIN
 RETURN QUERY
 WITH raw AS (
   SELECT 'APPLICATION'::text wt,a.id rid,a.application_number::text ref,a.assigned_to=_user mine,s.regulator_id r,s.sector_id se,s.sub_sector_id su,s.entity_id e
     FROM public.applications a CROSS JOIN LATERAL public.application_responsibility_scope(a.id) s
    WHERE k='licensing' AND a.status NOT IN ('draft','approved','rejected','cancelled','withdrawn','closed')
   UNION ALL
   SELECT 'REGISTRATION',g.id,g.registration_number::text,false,sx.regulator_id,g.sector_id,NULL::uuid,NULL::uuid
     FROM public.registrations g LEFT JOIN public.sectors sx ON sx.id=g.sector_id
    WHERE k='registration' AND g.status IN ('pending_review','in_progress','resubmission_required')
   UNION ALL
   SELECT 'COMPLAINT',c.id,c.complaint_number::text,c.investigator_id=_user,COALESCE(c.regulator_id,sx.regulator_id),l.sector_id,l.sub_sector_id,c.licensee_id
     FROM public.complaints c LEFT JOIN public.licensees l ON l.id=c.licensee_id LEFT JOIN public.sectors sx ON sx.id=l.sector_id
    WHERE k='complaints' AND c.closed_at IS NULL AND (c.investigator_id IS NULL OR c.investigator_id=_user)
   UNION ALL
   SELECT 'RETURN_REVIEW',f.id,COALESCE(f.filing_reference,'Return '||left(f.id::text,8)),true,sx.regulator_id,l.sector_id,l.sub_sector_id,f.entity_id
     FROM public.return_filings f LEFT JOIN public.licensees l ON l.id=f.entity_id LEFT JOIN public.sectors sx ON sx.id=l.sector_id
    WHERE k='returns' AND f.assigned_reviewer_id=_user AND upper(COALESCE(f.status,'')) NOT IN ('ACCEPTED','REJECTED','CLOSED','CANCELLED','WITHDRAWN')
   UNION ALL
   SELECT 'PRUDENTIAL_ACTION',pa.id,'Action '||left(pa.id::text,8),true,sx.regulator_id,l.sector_id,l.sub_sector_id,pa.entity_id
     FROM public.prudential_actions pa LEFT JOIN public.licensees l ON l.id=pa.entity_id LEFT JOIN public.sectors sx ON sx.id=l.sector_id
    WHERE k='prudential' AND pa.assigned_to=_user AND lower(COALESCE(pa.status,'')) NOT IN ('closed','completed','cancelled','waived')
   UNION ALL
   SELECT w.work_type,w.source_id,w.reference::text,true,sx.regulator_id,l.sector_id,l.sub_sector_id,w.entity_id
     FROM public.supervisory_work_item_source w
     LEFT JOIN public.supervisory_work_assignment sa ON sa.work_key=w.work_type||':'||w.source_id::text
     LEFT JOIN public.licensees l ON l.id=w.entity_id LEFT JOIN public.sectors sx ON sx.id=l.sector_id
    WHERE COALESCE(sa.assigned_to,w.owner_id)=_user AND w.work_type NOT IN ('APPLICATION_ASSESSMENT','COMPLAINT_HANDLING','PROVIDER_SUBMISSION_ACCEPTANCE','ESCALATION_RESPONSE')
      AND upper(COALESCE(w.domain_code,'')) NOT IN ('AML_CFT','AML')
      AND k=CASE WHEN w.work_type LIKE 'COMPLAINT%' THEN 'complaints' WHEN w.work_type LIKE 'ENFORCEMENT%' THEN 'enforcement'
                 WHEN upper(COALESCE(w.domain_code,'')) IN ('CONDUCT','MARKET_CONDUCT') THEN 'market_conduct'
                 WHEN w.work_type LIKE 'EXAMINATION%' AND public.has_permission(_user,'inspection_management','view') THEN 'inspection' WHEN upper(COALESCE(w.domain_code,''))='PRUDENTIAL' THEN 'prudential' END
 )
 SELECT raw.wt,raw.rid,raw.ref,COALESCE(raw.mine,false),raw.r,raw.se,raw.su,raw.e FROM raw
  WHERE (raw.r IS NULL OR raw.r=_regulator_id)
    AND (_kind IS NULL OR (_kind='sector' AND raw.se=_sector_id) OR (_kind='sub_sector' AND raw.su=_sub_sector_id) OR (_kind='entity' AND raw.e=_entity_id)
         OR (COALESCE(raw.mine,false) AND raw.se IS NULL AND raw.e IS NULL));
END $$;

-- Rights that let someone pass each kind of work to another person today.
CREATE OR REPLACE FUNCTION public.staff_work_reassign_permissions(_function_key text) RETURNS text[] LANGUAGE sql IMMUTABLE SET search_path=public AS $$
  SELECT CASE _function_key
    WHEN 'registration' THEN ARRAY['registration_management.workflow_action','registration_management.approve']
    WHEN 'complaints' THEN ARRAY['complaint_management.assign']
    WHEN 'returns' THEN ARRAY['returns_management.review','returns_management.approve']
    WHEN 'market_conduct' THEN ARRAY['market_conduct.approve','supervisory_spine.edit','supervisory_spine.assign']
    WHEN 'enforcement' THEN ARRAY['enforcement_management.edit','enforcement_management.workflow_action','supervisory_spine.edit','supervisory_spine.assign','inspection_management.edit']
    WHEN 'inspection' THEN ARRAY['inspection_management.edit','supervisory_spine.edit','supervisory_spine.assign','prudential_supervision.manage_remediation']
    WHEN 'prudential' THEN ARRAY['supervisory_spine.edit','supervisory_spine.assign','prudential_supervision.manage_remediation','inspection_management.edit']
  END;
$$;

-- Affected open items that this person will no longer cover, and whether someone else can open and reassign
-- each. Super Administrators are deliberately not counted: they can always step in, so counting them would
-- make the safeguard meaningless.
CREATE OR REPLACE FUNCTION public.staff_responsibility_affected_work(_user uuid,_function_id uuid,_regulator_id uuid,_kind text,_sector_id uuid,_sub_sector_id uuid,_entity_id uuid,_assume_lost boolean)
RETURNS TABLE(work_type text,record_id uuid,reference text,assigned boolean,has_successor boolean) LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public AS $$
DECLARE k text:=(SELECT key FROM public.regulatory_functions WHERE id=_function_id); perms text[]; pool uuid[];
BEGIN
 perms:=CASE WHEN k='licensing' THEN ARRAY['application_management.edit'] ELSE public.staff_work_reassign_permissions(k) END;
 IF perms IS NULL THEN RETURN; END IF;
 SELECT COALESCE(array_agg(c.u),'{}') INTO pool FROM (SELECT DISTINCT ur.user_id u FROM public.sec_user_roles ur WHERE ur.status='active') c
  WHERE c.u<>_user AND NOT public.is_super_admin(c.u) AND public.regulatory_staff_identity_ok(c.u) AND public.has_any_permission(c.u,perms);
 RETURN QUERY
  SELECT w.work_type,w.record_id,w.reference,w.assigned,
    CASE WHEN w.work_type='APPLICATION' THEN EXISTS(SELECT 1 FROM unnest(pool) c(u) WHERE public.can_read_application(c.u,w.record_id) AND public.application_assignee_eligible(c.u,w.record_id))
         ELSE EXISTS(SELECT 1 FROM unnest(pool) c(u) WHERE (w.regulator_id IS NULL OR w.regulator_id=ANY(public.sec_user_regulators(c.u)))
                AND NOT public.staff_function_ended(c.u,_function_id)
                AND ((w.sector_id IS NULL AND w.entity_id IS NULL) OR public.staff_portfolio_allows(c.u,w.regulator_id,_function_id,w.sector_id,w.sub_sector_id,w.entity_id))) END
    FROM public.staff_responsibility_open_work(_user,_function_id,_regulator_id,_kind,_sector_id,_sub_sector_id,_entity_id) w
   WHERE _assume_lost OR CASE WHEN w.work_type='APPLICATION' THEN NOT public.application_within_responsibility(_user,w.record_id)
        ELSE public.staff_function_ended(_user,_function_id) OR NOT ((w.sector_id IS NULL AND w.entity_id IS NULL) OR public.staff_portfolio_allows(_user,w.regulator_id,_function_id,w.sector_id,w.sub_sector_id,w.entity_id)) END;
END $$;

CREATE OR REPLACE FUNCTION public.staff_responsibility_continuity_require(_user uuid,_function_id uuid,_regulator_id uuid,_kind text,_sector_id uuid,_sub_sector_id uuid,_entity_id uuid,_assume_lost boolean) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE f record; rows jsonb; n int; refs text;
BEGIN
 FOR f IN SELECT rf.id,rf.name FROM public.regulatory_functions rf WHERE rf.status='active' AND rf.module_key IS DISTINCT FROM 'aml_supervision' AND (_function_id IS NULL OR rf.id=_function_id) ORDER BY rf.id LOOP
  -- Two administrators cannot each remove the last-but-one person at the same moment.
  PERFORM pg_advisory_xact_lock(hashtextextended('responsibility-continuity:'||COALESCE(_regulator_id::text,'')||':'||f.id::text,0));
  SELECT COALESCE(jsonb_agg(to_jsonb(a)||jsonb_build_object('area',f.name) ORDER BY a.has_successor,a.reference),'[]'),count(*) FILTER (WHERE NOT a.has_successor),
         string_agg(a.reference,', ' ORDER BY a.reference) FILTER (WHERE NOT a.has_successor)
    INTO rows,n,refs FROM public.staff_responsibility_affected_work(_user,f.id,_regulator_id,_kind,_sector_id,_sub_sector_id,_entity_id,_assume_lost) a;
  IF COALESCE(current_setting('app.responsibility_preview',true),'')='on' THEN
   PERFORM set_config('app.responsibility_preview_rows',(COALESCE(NULLIF(current_setting('app.responsibility_preview_rows',true),''),'[]')::jsonb||rows)::text,true);
  ELSIF n>0 THEN
   RAISE EXCEPTION 'OPEN_WORK_WITHOUT_OWNER: % open % in % would be left with nobody able to open and reassign %: %. Give another eligible officer or supervisor responsibility for this area first, or finish the work.',
     n,CASE WHEN n=1 THEN 'item' ELSE 'items' END,f.name,CASE WHEN n=1 THEN 'it' ELSE 'them' END,left(refs,300) USING ERRCODE='P0001';
  END IF;
 END LOOP;
END $$;

CREATE OR REPLACE FUNCTION public.staff_responsibility_continuity_check() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE p public.staff_portfolios; s public.staff_portfolio_scopes; new_end timestamptz; old_end timestamptz; lost boolean:=false; future boolean:=false;
BEGIN
 IF TG_TABLE_NAME='staff_portfolio_scopes' THEN
  SELECT * INTO p FROM public.staff_portfolios WHERE id=OLD.portfolio_id;
  IF p.id IS NULL THEN RETURN NULL; END IF;
  old_end:=COALESCE(OLD.effective_to,p.effective_to,'infinity');
  IF OLD.ended_at IS NOT NULL OR old_end<=now() OR COALESCE(OLD.effective_from,p.effective_from)>now() THEN RETURN NULL; END IF;
  IF TG_OP='DELETE' THEN lost:=true;
  ELSE
   new_end:=COALESCE(NEW.effective_to,p.effective_to,'infinity');
   lost:=NEW.ended_at IS NOT NULL OR new_end<=now() OR COALESCE(NEW.effective_from,p.effective_from)>now();
   future:=NOT lost AND new_end<old_end;
  END IF;
  IF lost OR future THEN PERFORM public.staff_responsibility_continuity_require(p.user_id,p.regulatory_function_id,p.regulator_id,OLD.scope_kind,OLD.sector_id,OLD.sub_sector_id,OLD.entity_id,future); END IF;
  RETURN NULL;
 END IF;
 old_end:=COALESCE(OLD.effective_to,'infinity');
 IF OLD.status<>'active' OR old_end<=now() OR OLD.effective_from>now() THEN RETURN NULL; END IF;
 IF TG_OP='DELETE' THEN lost:=true;
 ELSE
  new_end:=COALESCE(NEW.effective_to,'infinity');
  lost:=NEW.status<>'active' OR new_end<=now() OR NEW.effective_from>now() OR NEW.user_id<>OLD.user_id OR NEW.regulator_id<>OLD.regulator_id
     OR NEW.regulatory_function_id IS DISTINCT FROM OLD.regulatory_function_id OR (OLD.coverage_mode='all' AND NEW.coverage_mode='listed');
  future:=NOT lost AND new_end<old_end;
 END IF;
 IF NOT (lost OR future) THEN RETURN NULL; END IF;
 IF OLD.coverage_mode='all' THEN
  PERFORM public.staff_responsibility_continuity_require(OLD.user_id,OLD.regulatory_function_id,OLD.regulator_id,NULL,NULL,NULL,NULL,future);
 ELSE
  FOR s IN SELECT * FROM public.staff_portfolio_scopes x WHERE x.portfolio_id=OLD.id AND x.ended_at IS NULL AND COALESCE(x.effective_from,OLD.effective_from)<=now() AND COALESCE(x.effective_to,'infinity')>now() LOOP
   PERFORM public.staff_responsibility_continuity_require(OLD.user_id,OLD.regulatory_function_id,OLD.regulator_id,s.scope_kind,s.sector_id,s.sub_sector_id,s.entity_id,future);
  END LOOP;
 END IF;
 RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER staff_portfolio_continuity AFTER UPDATE OR DELETE ON public.staff_portfolios DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.staff_responsibility_continuity_check();
CREATE CONSTRAINT TRIGGER staff_scope_continuity AFTER UPDATE OR DELETE ON public.staff_portfolio_scopes DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.staff_responsibility_continuity_check();

-- What a removal would affect. Runs the real change, reads the result and undoes it.
CREATE OR REPLACE FUNCTION public.staff_responsibility_removal_preview(_user_id uuid,_sector_id uuid DEFAULT NULL,_function_ids uuid[] DEFAULT NULL,_portfolio_id uuid DEFAULT NULL) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE exp jsonb; reg uuid; d text;
BEGIN
 PERFORM public.regulatory_structure_assert_admin(auth.uid());
 BEGIN
  PERFORM set_config('app.responsibility_preview','on',true); PERFORM set_config('app.responsibility_preview_rows','[]',true);
  IF _portfolio_id IS NOT NULL THEN PERFORM public.staff_portfolio_end(_portfolio_id,now());
  ELSE
   SELECT regulator_id INTO reg FROM public.sectors WHERE id=_sector_id;
   SELECT COALESCE(jsonb_agg(jsonb_build_object('id',x.id,'updated_at',x.updated_at) ORDER BY x.id),'[]') INTO exp FROM public.staff_portfolios x WHERE x.user_id=_user_id AND x.regulator_id=reg;
   PERFORM public.staff_sector_responsibilities_change(_user_id,_sector_id,COALESCE(_function_ids,'{}'),true,NULL,NULL,NULL,NULL,exp);
  END IF;
  RAISE EXCEPTION 'responsibility_preview_done' USING ERRCODE='P0099',DETAIL=COALESCE(NULLIF(current_setting('app.responsibility_preview_rows',true),''),'[]');
 EXCEPTION WHEN SQLSTATE 'P0099' THEN GET STACKED DIAGNOSTICS d=PG_EXCEPTION_DETAIL;
 END;
 RETURN jsonb_build_object('items',d::jsonb,'blocked',EXISTS(SELECT 1 FROM jsonb_array_elements(d::jsonb) i WHERE NOT (i->>'has_successor')::boolean));
END $$;

REVOKE ALL ON FUNCTION public.application_responsibility_scope(uuid),public.application_assignee_eligible(uuid,uuid),public.staff_responsibility_open_work(uuid,uuid,uuid,text,uuid,uuid,uuid),public.staff_work_reassign_permissions(text),public.staff_responsibility_affected_work(uuid,uuid,uuid,text,uuid,uuid,uuid,boolean),public.staff_responsibility_continuity_require(uuid,uuid,uuid,text,uuid,uuid,uuid,boolean),public.staff_responsibility_continuity_check() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.application_responsibility_scope(uuid),public.application_assignee_eligible(uuid,uuid),public.staff_responsibility_open_work(uuid,uuid,uuid,text,uuid,uuid,uuid),public.staff_work_reassign_permissions(text),public.staff_responsibility_affected_work(uuid,uuid,uuid,text,uuid,uuid,uuid,boolean),public.staff_responsibility_continuity_require(uuid,uuid,uuid,text,uuid,uuid,uuid,boolean),public.staff_responsibility_continuity_check() TO service_role;
REVOKE ALL ON FUNCTION public.application_eligible_assignees(uuid[]),public.applications_needing_reassignment(),public.staff_responsibility_removal_preview(uuid,uuid,uuid[],uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.application_eligible_assignees(uuid[]),public.applications_needing_reassignment(),public.staff_responsibility_removal_preview(uuid,uuid,uuid[],uuid) TO authenticated,service_role;

CREATE OR REPLACE FUNCTION public.staff_sector_responsibilities_change(_user_id uuid, _sector_id uuid, _function_ids uuid[], _replace boolean DEFAULT false, _effective_from timestamp with time zone DEFAULT NULL::timestamp with time zone, _effective_to timestamp with time zone DEFAULT NULL::timestamp with time zone, _notes text DEFAULT NULL::text, _team_id uuid DEFAULT NULL::uuid, _expected jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE reg uuid; fn uuid; pid uuid; s public.staff_portfolio_scopes; p public.staff_portfolios; v_current jsonb; oldrow jsonb;
BEGIN
  SET CONSTRAINTS public.staff_portfolio_continuity, public.staff_scope_continuity DEFERRED;
 PERFORM public.regulatory_structure_assert_admin(auth.uid());
 PERFORM public.regulatory_structure_assert_staff(_user_id);
 SELECT regulator_id INTO reg FROM public.sectors WHERE id=_sector_id AND status='active';
 IF reg IS NULL THEN RAISE EXCEPTION 'No regulator is configured for this active sector.'; END IF;
 PERFORM public.staff_responsibility_actor_require(_user_id,reg);
 PERFORM pg_advisory_xact_lock(hashtextextended('staff-responsibility:'||_user_id::text,0));
 SELECT COALESCE(jsonb_agg(jsonb_build_object('id',x.id,'updated_at',x.updated_at) ORDER BY x.id),'[]') INTO v_current FROM public.staff_portfolios x WHERE x.user_id=_user_id AND x.regulator_id=reg;
 IF _expected IS NULL OR _expected<>v_current THEN RAISE EXCEPTION 'Responsibilities changed. Reload and try again.' USING ERRCODE='40001'; END IF;
 IF _function_ids IS NULL THEN RAISE EXCEPTION 'Select the areas of work.'; END IF;
 IF _effective_to IS NOT NULL AND _effective_to<=COALESCE(_effective_from,now()) THEN RAISE EXCEPTION 'The end date must be after the start date.'; END IF;
 IF _team_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.regulatory_teams t WHERE t.id=_team_id AND t.regulator_id=reg AND t.status='active' AND public.regulatory_team_membership_active(_user_id,t.id)) THEN RAISE EXCEPTION 'The person must belong to an active unit under this regulator.'; END IF;
 FOREACH fn IN ARRAY _function_ids LOOP
  IF NOT EXISTS(SELECT 1 FROM public.regulatory_functions WHERE id=fn AND status='active' AND module_key IS DISTINCT FROM 'aml_supervision') THEN RAISE EXCEPTION 'Select a supported active area of work.'; END IF;
 END LOOP;
 IF _replace THEN
  FOR s IN SELECT ss.* FROM public.staff_portfolio_scopes ss JOIN public.staff_portfolios pp ON pp.id=ss.portfolio_id WHERE pp.user_id=_user_id AND pp.regulator_id=reg AND pp.status='active' AND ss.scope_kind='sector' AND ss.sector_id=_sector_id AND ss.ended_at IS NULL AND NOT(pp.regulatory_function_id=ANY(_function_ids)) AND pp.regulatory_function_id NOT IN(SELECT id FROM public.regulatory_functions WHERE module_key='aml_supervision') LOOP
   oldrow:=to_jsonb(s);
   UPDATE public.staff_portfolio_scopes SET ended_at=now() WHERE id=s.id;
   UPDATE public.staff_portfolios SET coverage_mode='listed',updated_at=clock_timestamp() WHERE id=s.portfolio_id;
   PERFORM public.regulatory_structure_audit('END','staff_portfolio_scope',s.id,oldrow,(SELECT to_jsonb(x) FROM public.staff_portfolio_scopes x WHERE x.id=s.id));
  END LOOP;
 END IF;
 FOREACH fn IN ARRAY _function_ids LOOP
  SELECT * INTO p FROM public.staff_portfolios WHERE user_id=_user_id AND regulator_id=reg AND regulatory_function_id=fn AND status='active' ORDER BY created_at,id LIMIT 1;
  IF p.id IS NULL THEN
   INSERT INTO public.staff_portfolios(user_id,regulator_id,regulatory_function_id,team_id,coverage_mode,effective_from,status,created_by) VALUES(_user_id,reg,fn,_team_id,'listed',now(),'active',auth.uid()) RETURNING * INTO p;
   PERFORM public.regulatory_structure_audit('CREATE','staff_portfolio',p.id,NULL,to_jsonb(p));
  ELSIF p.coverage_mode='all' THEN
   RAISE EXCEPTION 'This person already has all-sector coverage. Edit the whole responsibility explicitly instead.';
  END IF;
  IF p.effective_from>COALESCE(_effective_from,now()) OR (p.effective_to IS NOT NULL AND (p.effective_to<=now() OR _effective_to IS NULL OR _effective_to>p.effective_to)) THEN RAISE EXCEPTION 'Edit the whole responsibility dates first; this sector is outside its period.'; END IF;
  SELECT * INTO s FROM public.staff_portfolio_scopes WHERE portfolio_id=p.id AND scope_kind='sector' AND sector_id=_sector_id AND ended_at IS NULL ORDER BY created_at,id LIMIT 1;
  IF s.id IS NULL THEN
   INSERT INTO public.staff_portfolio_scopes(portfolio_id,scope_kind,sector_id,effective_from,effective_to,notes,created_by) VALUES(p.id,'sector',_sector_id,COALESCE(_effective_from,now()),_effective_to,_notes,auth.uid()) RETURNING * INTO s;
   PERFORM public.regulatory_structure_audit('CREATE','staff_portfolio_scope',s.id,NULL,to_jsonb(s));
  ELSIF _replace THEN
   oldrow:=to_jsonb(s);
   UPDATE public.staff_portfolio_scopes SET effective_from=COALESCE(_effective_from,effective_from),effective_to=COALESCE(_effective_to,effective_to),notes=COALESCE(_notes,notes) WHERE id=s.id RETURNING * INTO s;
   PERFORM public.regulatory_structure_audit('UPDATE','staff_portfolio_scope',s.id,oldrow,to_jsonb(s));
  END IF;
  UPDATE public.staff_portfolios SET updated_at=clock_timestamp() WHERE id=p.id;
 END LOOP;
SET CONSTRAINTS public.staff_portfolio_continuity, public.staff_scope_continuity IMMEDIATE;
 RETURN jsonb_build_object('ok',true);
END $function$;

CREATE OR REPLACE FUNCTION public.staff_portfolio_scope_remove(_scope_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE s public.staff_portfolio_scopes; p public.staff_portfolios;
BEGIN
 SET CONSTRAINTS public.staff_portfolio_continuity, public.staff_scope_continuity DEFERRED;
 SELECT * INTO s FROM public.staff_portfolio_scopes WHERE id=_scope_id;
 IF s.id IS NULL THEN RAISE EXCEPTION 'Coverage does not exist.'; END IF;
 SELECT * INTO p FROM public.staff_portfolios WHERE id=s.portfolio_id;
 PERFORM public.staff_responsibility_actor_require(p.user_id,p.regulator_id);
 PERFORM pg_advisory_xact_lock(hashtextextended('staff-responsibility:'||p.user_id::text,0));
 IF p.regulatory_function_id=(SELECT id FROM public.regulatory_functions WHERE module_key='aml_supervision') THEN
 DELETE FROM public.staff_portfolio_scopes WHERE id=_scope_id;
 PERFORM public.regulatory_structure_audit('DELETE','staff_portfolio_scope',s.id,to_jsonb(s),NULL);
 RETURN jsonb_build_object('id',s.id);
 END IF;
 UPDATE public.staff_portfolio_scopes SET ended_at=COALESCE(ended_at,now()) WHERE id=_scope_id;
 UPDATE public.staff_portfolios SET coverage_mode='listed',updated_at=clock_timestamp() WHERE id=p.id;
 PERFORM public.regulatory_structure_audit('END','staff_portfolio_scope',s.id,to_jsonb(s),(SELECT to_jsonb(x) FROM public.staff_portfolio_scopes x WHERE x.id=s.id));
 SET CONSTRAINTS public.staff_portfolio_continuity, public.staff_scope_continuity IMMEDIATE;
 RETURN jsonb_build_object('id',s.id);
END $function$;

CREATE OR REPLACE FUNCTION public.staff_portfolio_end(_portfolio_id uuid, _effective_to timestamp with time zone DEFAULT now())
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_actor uuid := auth.uid(); v_old jsonb;
BEGIN
  SET CONSTRAINTS public.staff_portfolio_continuity, public.staff_scope_continuity DEFERRED;
  PERFORM public.regulatory_structure_assert_admin(v_actor);
 PERFORM public.staff_responsibility_actor_require((SELECT user_id FROM public.staff_portfolios WHERE id=_portfolio_id),(SELECT regulator_id FROM public.staff_portfolios WHERE id=_portfolio_id));
 PERFORM pg_advisory_xact_lock(hashtextextended('staff-responsibility:'||(SELECT user_id::text FROM public.staff_portfolios WHERE id=_portfolio_id),0));
  SELECT to_jsonb(s) INTO v_old FROM public.staff_portfolios s WHERE s.id = _portfolio_id;
  IF v_old IS NULL THEN RAISE EXCEPTION 'NOT_FOUND: responsibility does not exist'; END IF;
  UPDATE public.staff_portfolios
     SET status = 'inactive', effective_to = coalesce(_effective_to, now()), updated_at = now()
   WHERE id = _portfolio_id;
  PERFORM public.regulatory_structure_audit('UPDATE','staff_portfolio',_portfolio_id,v_old,
    to_jsonb((SELECT s FROM public.staff_portfolios s WHERE s.id = _portfolio_id)));
SET CONSTRAINTS public.staff_portfolio_continuity, public.staff_scope_continuity IMMEDIATE;
  RETURN jsonb_build_object('id', _portfolio_id);
END; $function$;

CREATE OR REPLACE FUNCTION public.staff_portfolio_replace(_portfolio_id uuid, _expected_updated_at timestamp with time zone, _scope_items jsonb, _all boolean, _effective_from timestamp with time zone, _effective_to timestamp with time zone, _notes text, _team_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE p public.staff_portfolios; s public.staff_portfolio_scopes; item jsonb; sid uuid; subid uuid; eid uuid; foundid uuid; oldrow jsonb;
BEGIN
  SET CONSTRAINTS public.staff_portfolio_continuity, public.staff_scope_continuity DEFERRED;
 SELECT * INTO p FROM public.staff_portfolios WHERE id=_portfolio_id;
 IF p.id IS NULL THEN RAISE EXCEPTION 'Responsibility does not exist.'; END IF;
 PERFORM public.staff_responsibility_actor_require(p.user_id,p.regulator_id);
 PERFORM pg_advisory_xact_lock(hashtextextended('staff-responsibility:'||p.user_id::text,0));
 SELECT * INTO p FROM public.staff_portfolios WHERE id=_portfolio_id FOR UPDATE;
 IF _expected_updated_at IS NULL OR p.updated_at<>_expected_updated_at THEN RAISE EXCEPTION 'Responsibilities changed. Reload and try again.' USING ERRCODE='40001'; END IF;
 IF p.regulatory_function_id=(SELECT id FROM public.regulatory_functions WHERE module_key='aml_supervision') THEN RAISE EXCEPTION 'AML/CFT responsibilities are unchanged in this enhancement.'; END IF;
 IF jsonb_typeof(_scope_items) IS DISTINCT FROM 'array' THEN RAISE EXCEPTION 'Coverage must be a list.'; END IF;
 IF _all AND jsonb_array_length(_scope_items)>0 THEN RAISE EXCEPTION 'All-sector coverage must not include listed scopes.'; END IF;
 IF _effective_to IS NOT NULL AND _effective_to<=COALESCE(_effective_from,p.effective_from) THEN RAISE EXCEPTION 'The end date must be after the start date.'; END IF;
 IF _team_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.regulatory_teams t WHERE t.id=_team_id AND t.regulator_id=p.regulator_id AND t.status='active' AND public.regulatory_team_membership_active(p.user_id,t.id)) THEN RAISE EXCEPTION 'The person must belong to an active compatible unit.'; END IF;
 FOR s IN SELECT * FROM public.staff_portfolio_scopes WHERE portfolio_id=p.id AND ended_at IS NULL LOOP
  IF _all OR NOT EXISTS(SELECT 1 FROM jsonb_array_elements(_scope_items) i WHERE i->>'scope_kind'=s.scope_kind AND nullif(i->>'sector_id','')::uuid IS NOT DISTINCT FROM s.sector_id AND nullif(i->>'sub_sector_id','')::uuid IS NOT DISTINCT FROM s.sub_sector_id AND nullif(i->>'entity_id','')::uuid IS NOT DISTINCT FROM s.entity_id) THEN
   oldrow:=to_jsonb(s); UPDATE public.staff_portfolio_scopes SET ended_at=now() WHERE id=s.id;
   PERFORM public.regulatory_structure_audit('END','staff_portfolio_scope',s.id,oldrow,(SELECT to_jsonb(x) FROM public.staff_portfolio_scopes x WHERE x.id=s.id));
  END IF;
 END LOOP;
 FOR item IN SELECT * FROM jsonb_array_elements(_scope_items) LOOP
  sid:=nullif(item->>'sector_id','')::uuid; subid:=nullif(item->>'sub_sector_id','')::uuid; eid:=nullif(item->>'entity_id','')::uuid;
  IF item->>'scope_kind'='sub_sector' THEN SELECT sector_id INTO sid FROM public.sub_sectors WHERE id=subid; END IF;
  IF item->>'scope_kind'='entity' THEN sid:=NULL;subid:=NULL; END IF;
  SELECT id INTO foundid FROM public.staff_portfolio_scopes WHERE portfolio_id=p.id AND ended_at IS NULL AND scope_kind=item->>'scope_kind' AND sector_id IS NOT DISTINCT FROM sid AND sub_sector_id IS NOT DISTINCT FROM subid AND entity_id IS NOT DISTINCT FROM eid;
  IF foundid IS NULL THEN
   INSERT INTO public.staff_portfolio_scopes(portfolio_id,scope_kind,sector_id,sub_sector_id,entity_id,created_by) VALUES(p.id,item->>'scope_kind',sid,subid,eid,auth.uid()) RETURNING * INTO s;
   PERFORM public.regulatory_structure_audit('CREATE','staff_portfolio_scope',s.id,NULL,to_jsonb(s));
  END IF;
 END LOOP;
 oldrow:=to_jsonb(p);
 UPDATE public.staff_portfolios SET coverage_mode=CASE WHEN _all THEN 'all' ELSE 'listed' END,effective_from=COALESCE(_effective_from,effective_from),effective_to=_effective_to,notes=_notes,team_id=_team_id,updated_at=clock_timestamp() WHERE id=p.id RETURNING * INTO p;
 PERFORM public.regulatory_structure_audit('UPDATE','staff_portfolio',p.id,oldrow,to_jsonb(p));
SET CONSTRAINTS public.staff_portfolio_continuity, public.staff_scope_continuity IMMEDIATE;
 RETURN jsonb_build_object('ok',true,'id',p.id);
END $function$;

CREATE OR REPLACE FUNCTION public.staff_portfolio_upsert(_user_id uuid, _regulator_id uuid, _regulatory_function_id uuid, _team_id uuid DEFAULT NULL::uuid, _effective_from timestamp with time zone DEFAULT now(), _effective_to timestamp with time zone DEFAULT NULL::timestamp with time zone, _status text DEFAULT 'active'::text, _notes text DEFAULT NULL::text, _id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_actor uuid := auth.uid(); v_id uuid; v_old jsonb;
BEGIN
  SET CONSTRAINTS public.staff_portfolio_continuity, public.staff_scope_continuity DEFERRED;
  PERFORM public.regulatory_structure_assert_admin(v_actor);
  PERFORM public.regulatory_structure_assert_staff(_user_id);
  PERFORM public.staff_responsibility_actor_require(_user_id,_regulator_id);
  PERFORM pg_advisory_xact_lock(hashtextextended('staff-responsibility:'||_user_id::text,0));
  IF _status NOT IN ('active','inactive','requires_admin_review') THEN
    RAISE EXCEPTION 'BAD_INPUT: unknown status %', _status;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.regulators WHERE id = _regulator_id) THEN
    RAISE EXCEPTION 'BAD_INPUT: unknown regulator';
  END IF;
  IF _regulatory_function_id IS NULL OR NOT EXISTS (
       SELECT 1 FROM public.regulatory_functions
        WHERE id = _regulatory_function_id AND status = 'active') THEN
    RAISE EXCEPTION 'BAD_INPUT: an active regulatory function must be selected';
  END IF;
  IF _team_id IS NOT NULL THEN
    IF NOT EXISTS (SELECT 1 FROM public.regulatory_teams
                    WHERE id = _team_id AND regulator_id = _regulator_id AND status = 'active') THEN
      RAISE EXCEPTION 'BAD_INPUT: the team does not belong to this regulator or is inactive';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.regulatory_team_members
                    WHERE team_id = _team_id AND user_id = _user_id AND status = 'active') THEN
      RAISE EXCEPTION 'BAD_INPUT: the person must be an active member of the selected team';
    END IF;
  END IF;
  IF _effective_to IS NOT NULL AND _effective_to < _effective_from THEN
    RAISE EXCEPTION 'BAD_INPUT: the end date cannot precede the start date';
  END IF;

  IF _id IS NULL THEN
    IF EXISTS (SELECT 1 FROM public.staff_portfolios
                WHERE user_id = _user_id AND regulator_id = _regulator_id
                  AND regulatory_function_id = _regulatory_function_id AND status = 'active') THEN
      RAISE EXCEPTION 'BAD_INPUT: this person already holds an active responsibility for that function';
    END IF;
    INSERT INTO public.staff_portfolios (user_id, regulator_id, regulatory_function_id, team_id,
                                         effective_from, effective_to, status, notes, created_by)
    VALUES (_user_id, _regulator_id, _regulatory_function_id, _team_id,
            _effective_from, _effective_to, _status, _notes, v_actor)
    RETURNING id INTO v_id;
    PERFORM public.regulatory_structure_audit('CREATE','staff_portfolio',v_id,NULL,
      to_jsonb((SELECT s FROM public.staff_portfolios s WHERE s.id = v_id)));
  ELSE
    SELECT to_jsonb(s) INTO v_old FROM public.staff_portfolios s WHERE s.id = _id;
    IF v_old IS NULL THEN RAISE EXCEPTION 'NOT_FOUND: responsibility does not exist'; END IF;
    UPDATE public.staff_portfolios
       SET user_id = _user_id, regulator_id = _regulator_id,
           regulatory_function_id = _regulatory_function_id, team_id = _team_id,
           effective_from = _effective_from, effective_to = _effective_to,
           status = _status, notes = _notes, updated_at = now()
     WHERE id = _id;
    v_id := _id;
    PERFORM public.regulatory_structure_audit('UPDATE','staff_portfolio',v_id,v_old,
      to_jsonb((SELECT s FROM public.staff_portfolios s WHERE s.id = v_id)));
  END IF;

SET CONSTRAINTS public.staff_portfolio_continuity, public.staff_scope_continuity IMMEDIATE;
  RETURN jsonb_build_object('id', v_id);
END; $function$;

CREATE OR REPLACE FUNCTION public.staff_responsibilities_batch_save(_user_id uuid, _items jsonb, _dry_run boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_actor uuid := auth.uid();
  v_item jsonb;
  v_results jsonb := '[]'::jsonb;
  v_errors jsonb := '[]'::jsonb;
  v_seen uuid[] := '{}';
  v_fn uuid; v_reg uuid; v_team uuid; v_kind text; v_vals uuid[]; v_mode text;
  v_from timestamptz; v_to timestamptz; v_notes text;
  v_existing_id uuid; v_fn_name text; v_val uuid; v_sec uuid; v_sub uuid;
  v_pid uuid; v_old jsonb; v_scope_id uuid; v_created int; v_updated int;
BEGIN
  SET CONSTRAINTS public.staff_portfolio_continuity, public.staff_scope_continuity DEFERRED;
  PERFORM public.regulatory_structure_assert_admin(v_actor);
  PERFORM public.regulatory_structure_assert_staff(_user_id);
 PERFORM pg_advisory_xact_lock(hashtextextended('staff-responsibility:'||_user_id::text,0));

  IF _items IS NULL OR jsonb_typeof(_items) <> 'array' OR jsonb_array_length(_items) = 0 THEN
    RAISE EXCEPTION 'BAD_INPUT: at least one area of work must be selected';
  END IF;

  -- ---------- PASS 1: validate everything before any write ----------
  FOR v_item IN SELECT * FROM jsonb_array_elements(_items) LOOP
    v_fn   := nullif(v_item->>'regulatory_function_id','')::uuid;
    v_reg  := nullif(v_item->>'regulator_id','')::uuid;
    v_team := nullif(v_item->>'team_id','')::uuid;
 PERFORM public.staff_responsibility_actor_require(_user_id,v_reg);
    v_kind := coalesce(nullif(v_item->>'applies_to',''),'all');
    v_mode := lower(coalesce(nullif(v_item->>'mode',''),'create'));
    v_vals := CASE WHEN v_item ? 'values' AND jsonb_typeof(v_item->'values') = 'array'
                   THEN (SELECT coalesce(array_agg((x)::uuid), '{}'::uuid[])
                           FROM jsonb_array_elements_text(v_item->'values') x)
                   ELSE '{}'::uuid[] END;
    v_fn_name := (SELECT name FROM public.regulatory_functions WHERE id = v_fn);

    IF v_fn IS NULL OR NOT EXISTS (SELECT 1 FROM public.regulatory_functions
                                    WHERE id = v_fn AND status = 'active') THEN
      v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
        'code','INVALID_FUNCTION','message','An active area of work must be selected.');
      CONTINUE;
    END IF;

    IF v_fn = ANY (v_seen) THEN
      v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'code','DUPLICATE_FUNCTION_IN_BATCH',
        'message','The same area of work was submitted twice.');
      CONTINUE;
    END IF;
    v_seen := v_seen || v_fn;

    IF v_mode NOT IN ('create','update','skip') THEN
      v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'code','INVALID_MODE','message','Unknown instruction.');
      CONTINUE;
    END IF;

    IF v_kind NOT IN ('all','sector','sub_sector','entity') THEN
      v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'code','INVALID_SCOPE_KIND','message','Unknown coverage type.');
      CONTINUE;
    END IF;

    IF v_kind <> 'all' AND coalesce(array_length(v_vals,1),0) = 0 THEN
      v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'code','COVERAGE_REQUIRED',
        'message','Select at least one item for the chosen coverage.');
      CONTINUE;
    END IF;

    IF v_reg IS NULL OR NOT EXISTS (SELECT 1 FROM public.regulators WHERE id = v_reg) THEN
      v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'code','REGULATOR_COVERAGE_NOT_CONFIGURED',
        'message','REGULATOR COVERAGE NOT CONFIGURED');
      CONTINUE;
    END IF;

    IF v_team IS NOT NULL THEN
      IF NOT EXISTS (SELECT 1 FROM public.regulatory_teams
                      WHERE id = v_team AND regulator_id = v_reg AND status = 'active') THEN
        v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
          'function_name', v_fn_name, 'code','TEAM_NOT_COMPATIBLE',
          'message','The selected team does not belong to this regulator or is inactive.');
        CONTINUE;
      END IF;
      IF NOT public.regulatory_team_membership_active(_user_id, v_team) THEN
        v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
          'function_name', v_fn_name, 'code','NOT_TEAM_MEMBER',
          'message','The person must be an active member of the selected team.');
        CONTINUE;
      END IF;
    END IF;

    -- coverage values must exist
    IF v_kind = 'sector' THEN
      FOREACH v_val IN ARRAY v_vals LOOP
        IF NOT EXISTS (SELECT 1 FROM public.sectors WHERE id = v_val) THEN
          v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
            'function_name', v_fn_name, 'code','UNKNOWN_SECTOR','message','Unknown sector selected.');
        END IF;
      END LOOP;
    ELSIF v_kind = 'sub_sector' THEN
      FOREACH v_val IN ARRAY v_vals LOOP
        IF NOT EXISTS (SELECT 1 FROM public.sub_sectors WHERE id = v_val) THEN
          v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
            'function_name', v_fn_name, 'code','UNKNOWN_SUB_SECTOR','message','Unknown sub-sector selected.');
        END IF;
      END LOOP;
    ELSIF v_kind = 'entity' THEN
      FOREACH v_val IN ARRAY v_vals LOOP
        IF NOT EXISTS (SELECT 1 FROM public.licensees WHERE id = v_val) THEN
          v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
            'function_name', v_fn_name, 'code','UNKNOWN_ENTITY','message','Unknown entity selected.');
        END IF;
      END LOOP;
    END IF;

    SELECT sp.id INTO v_existing_id FROM public.staff_portfolios sp
     WHERE sp.user_id = _user_id AND sp.regulator_id = v_reg
       AND sp.regulatory_function_id = v_fn AND sp.status = 'active' LIMIT 1;

    IF v_existing_id IS NOT NULL AND v_mode = 'create' THEN
      -- Never a duplicate insert: treated as an explicit skip.
      v_results := v_results || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'action','skipped_existing', 'portfolio_id', v_existing_id);
    ELSIF v_existing_id IS NULL AND v_mode = 'update' THEN
      v_results := v_results || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'action','planned_create');
    ELSE
      v_results := v_results || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name,
        'action', CASE WHEN v_mode = 'skip' THEN 'skipped'
                       WHEN v_existing_id IS NULL THEN 'planned_create'
                       ELSE 'planned_update' END,
        'portfolio_id', v_existing_id);
    END IF;
  END LOOP;

  IF jsonb_array_length(v_errors) > 0 THEN
    RETURN jsonb_build_object('ok', false, 'committed', false,
                              'errors', v_errors, 'results', v_results);
  END IF;
  IF _dry_run THEN
    RETURN jsonb_build_object('ok', true, 'committed', false,
                              'errors', v_errors, 'results', v_results);
  END IF;

  -- ---------- PASS 2: apply, all-or-nothing ----------
  v_created := 0; v_updated := 0; v_results := '[]'::jsonb;
  FOR v_item IN SELECT * FROM jsonb_array_elements(_items) LOOP
    v_fn   := nullif(v_item->>'regulatory_function_id','')::uuid;
    v_reg  := nullif(v_item->>'regulator_id','')::uuid;
    v_team := nullif(v_item->>'team_id','')::uuid;
 PERFORM public.staff_responsibility_actor_require(_user_id,v_reg);
    v_kind := coalesce(nullif(v_item->>'applies_to',''),'all');
    v_mode := lower(coalesce(nullif(v_item->>'mode',''),'create'));
    v_from := coalesce(nullif(v_item->>'effective_from','')::timestamptz, now());
    v_to   := nullif(v_item->>'effective_to','')::timestamptz;
    v_notes := nullif(v_item->>'notes','');
    v_fn_name := (SELECT name FROM public.regulatory_functions WHERE id = v_fn);
    v_vals := CASE WHEN v_item ? 'values' AND jsonb_typeof(v_item->'values') = 'array'
                   THEN (SELECT coalesce(array_agg((x)::uuid), '{}'::uuid[])
                           FROM jsonb_array_elements_text(v_item->'values') x)
                   ELSE '{}'::uuid[] END;

    IF v_to IS NOT NULL AND v_to < v_from THEN
      RAISE EXCEPTION 'BAD_INPUT: the end date cannot precede the start date';
    END IF;

    SELECT sp.id INTO v_existing_id FROM public.staff_portfolios sp
     WHERE sp.user_id = _user_id AND sp.regulator_id = v_reg
       AND sp.regulatory_function_id = v_fn AND sp.status = 'active' LIMIT 1;

    IF v_mode = 'skip' OR (v_existing_id IS NOT NULL AND v_mode = 'create') THEN
      v_results := v_results || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'action','skipped_existing', 'portfolio_id', v_existing_id);
      CONTINUE;
    END IF;

    IF v_existing_id IS NOT NULL AND v_mode='update' AND (NOT (v_item ? 'expected_updated_at') OR (v_item->>'expected_updated_at')::timestamptz IS DISTINCT FROM (SELECT updated_at FROM public.staff_portfolios WHERE id=v_existing_id)) THEN RAISE EXCEPTION 'Responsibilities changed. Reload and try again.' USING ERRCODE='40001'; END IF;
    IF v_existing_id IS NULL THEN
      INSERT INTO public.staff_portfolios (user_id, regulator_id, regulatory_function_id, team_id,
                                           effective_from, effective_to, status, notes, created_by)
      VALUES (_user_id, v_reg, v_fn, v_team, v_from, v_to, 'active', v_notes, v_actor)
      RETURNING id INTO v_pid;
      PERFORM public.regulatory_structure_audit('CREATE','staff_portfolio',v_pid,NULL,
        to_jsonb((SELECT s FROM public.staff_portfolios s WHERE s.id = v_pid)));
      v_created := v_created + 1;
    ELSE
      v_pid := v_existing_id;
      SELECT to_jsonb(s) INTO v_old FROM public.staff_portfolios s WHERE s.id = v_pid;
      UPDATE public.staff_portfolios
         SET team_id = v_team, effective_from = v_from, effective_to = v_to,
             notes = v_notes, updated_at = now()
       WHERE id = v_pid;
      PERFORM public.regulatory_structure_audit('UPDATE','staff_portfolio',v_pid,v_old,
        to_jsonb((SELECT s FROM public.staff_portfolios s WHERE s.id = v_pid)));
      v_updated := v_updated + 1;
    END IF;

    UPDATE public.staff_portfolios SET coverage_mode=CASE WHEN v_kind='all' THEN 'all' ELSE 'listed' END WHERE id=v_pid;
    -- Coverage: remove what is no longer selected, add what is new, never duplicate.
    FOR v_old IN
      SELECT to_jsonb(s) FROM public.staff_portfolio_scopes s WHERE s.portfolio_id = v_pid AND s.ended_at IS NULL
    LOOP
      v_scope_id := (v_old->>'id')::uuid;
      v_val := coalesce(
        CASE (v_old->>'scope_kind')
          WHEN 'sector' THEN nullif(v_old->>'sector_id','')::uuid
          WHEN 'sub_sector' THEN nullif(v_old->>'sub_sector_id','')::uuid
          ELSE nullif(v_old->>'entity_id','')::uuid END,
        '00000000-0000-0000-0000-000000000000'::uuid);
      IF v_kind = 'all' OR (v_old->>'scope_kind') <> v_kind OR NOT (v_val = ANY (v_vals)) THEN
        IF v_fn=(SELECT id FROM public.regulatory_functions WHERE module_key='aml_supervision') THEN DELETE FROM public.staff_portfolio_scopes WHERE id=v_scope_id; ELSE UPDATE public.staff_portfolio_scopes SET ended_at=now() WHERE id=v_scope_id; END IF;
        PERFORM public.regulatory_structure_audit('DELETE','staff_portfolio_scope',v_scope_id,v_old,NULL);
      END IF;
    END LOOP;

    IF v_kind <> 'all' THEN
      FOREACH v_val IN ARRAY v_vals LOOP
        v_sec := NULL; v_sub := NULL;
        IF v_kind = 'sector' THEN v_sec := v_val;
        ELSIF v_kind = 'sub_sector' THEN
          v_sub := v_val;
          SELECT ss.sector_id INTO v_sec FROM public.sub_sectors ss WHERE ss.id = v_val;
        ELSE
          v_sec := NULL; v_sub := NULL;
        END IF;

        IF EXISTS (
          SELECT 1 FROM public.staff_portfolio_scopes
           WHERE portfolio_id = v_pid AND scope_kind = v_kind AND ended_at IS NULL
             AND coalesce(sector_id,'00000000-0000-0000-0000-000000000000'::uuid)
                 = coalesce(v_sec,'00000000-0000-0000-0000-000000000000'::uuid)
             AND coalesce(sub_sector_id,'00000000-0000-0000-0000-000000000000'::uuid)
                 = coalesce(v_sub,'00000000-0000-0000-0000-000000000000'::uuid)
             AND coalesce(entity_id,'00000000-0000-0000-0000-000000000000'::uuid)
                 = coalesce(CASE WHEN v_kind = 'entity' THEN v_val END,
                            '00000000-0000-0000-0000-000000000000'::uuid)
        ) THEN CONTINUE; END IF;

        INSERT INTO public.staff_portfolio_scopes (portfolio_id, scope_kind, sector_id, sub_sector_id,
                                                   entity_id, created_by)
        VALUES (v_pid, v_kind, v_sec, v_sub,
                CASE WHEN v_kind = 'entity' THEN v_val END, v_actor)
        RETURNING id INTO v_scope_id;
        PERFORM public.regulatory_structure_audit('CREATE','staff_portfolio_scope',v_scope_id,NULL,
          to_jsonb((SELECT s FROM public.staff_portfolio_scopes s WHERE s.id = v_scope_id)));
      END LOOP;
    END IF;

    v_results := v_results || jsonb_build_object('regulatory_function_id', v_fn,
      'function_name', v_fn_name, 'portfolio_id', v_pid,
      'action', CASE WHEN v_existing_id IS NULL THEN 'created' ELSE 'updated' END);
  END LOOP;

SET CONSTRAINTS public.staff_portfolio_continuity, public.staff_scope_continuity IMMEDIATE;
  RETURN jsonb_build_object('ok', true, 'committed', true, 'errors', '[]'::jsonb,
                            'created', v_created, 'updated', v_updated, 'results', v_results);
END; $function$;

CREATE OR REPLACE FUNCTION public.application_triage_update(_application_ids uuid[], _priority integer DEFAULT NULL::integer, _priority_reason text DEFAULT NULL::text, _assigned_to uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_now timestamptz := now();
  v_id uuid;
  v_count integer := 0;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Not authenticated' USING ERRCODE = '42501';
  END IF;
  IF NOT public.has_permission(v_uid, 'application_management', 'edit') THEN
    RAISE EXCEPTION 'Application management authority required' USING ERRCODE = '42501';
  END IF;
  IF _application_ids IS NULL OR array_length(_application_ids, 1) IS NULL THEN
    RAISE EXCEPTION 'At least one application is required' USING ERRCODE = '22023';
  END IF;
  IF _priority IS NULL AND _assigned_to IS NULL THEN
    RAISE EXCEPTION 'Provide a priority or an assignee' USING ERRCODE = '22023';
  END IF;
  IF _priority IS NOT NULL AND (_priority < 1 OR _priority > 5) THEN
    RAISE EXCEPTION 'Priority must be between 1 and 5' USING ERRCODE = '22023';
  END IF;

  PERFORM set_config('app.workflow_mutation_context', 'trusted', true);

  FOREACH v_id IN ARRAY _application_ids LOOP
 IF NOT public.can_read_application(v_uid,v_id) THEN RAISE EXCEPTION 'Application is outside your responsibility.' USING ERRCODE='42501'; END IF;
 IF _assigned_to IS NOT NULL AND NOT public.application_assignee_eligible(_assigned_to,v_id) THEN RAISE EXCEPTION 'The selected officer is not eligible for this application.' USING ERRCODE='42501'; END IF;
    UPDATE public.applications
       SET priority        = COALESCE(_priority, priority),
           priority_reason = CASE WHEN _priority IS NOT NULL
                                  THEN NULLIF(trim(_priority_reason), '') ELSE priority_reason END,
           priority_set_by = CASE WHEN _priority IS NOT NULL THEN v_uid ELSE priority_set_by END,
           priority_set_at = CASE WHEN _priority IS NOT NULL THEN v_now ELSE priority_set_at END,
           assigned_to     = COALESCE(_assigned_to, assigned_to),
           assigned_by     = CASE WHEN _assigned_to IS NOT NULL THEN v_uid ELSE assigned_by END,
           assigned_at     = CASE WHEN _assigned_to IS NOT NULL THEN v_now ELSE assigned_at END,
           updated_at      = v_now
     WHERE id = v_id;
    IF FOUND THEN
      v_count := v_count + 1;
      PERFORM public.create_audit_log(
        v_uid, 'application_triage_updated', 'application', v_id::text, NULL,
        jsonb_build_object('priority', _priority, 'assigned_to', _assigned_to,
                           'priority_reason', _priority_reason), NULL);
    END IF;
  END LOOP;

  RETURN jsonb_build_object('success', true, 'updated', v_count);
END; $function$;

CREATE OR REPLACE FUNCTION public.sec_get_user_context()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  is_bypass boolean;
  ended text[] := '{}';
  result jsonb;
BEGIN
  IF uid IS NULL THEN
    RETURN jsonb_build_object('authenticated', false);
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.sec_user_roles ur
    JOIN public.sec_roles r ON r.id = ur.role_id
    WHERE ur.user_id = uid AND ur.status = 'active' AND r.is_break_glass
  ) INTO is_bypass;

  -- Areas of work whose every responsibility has ended are closed on screen as they are on the server.
  ended := public.my_ended_responsibility_modules();

  SELECT jsonb_build_object(
    'authenticated', true,
    'ended_modules', to_jsonb(ended),
    'user_id', uid,
    'is_bypass', is_bypass,
    'roles', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'id', r.id, 'key', r.key, 'name', r.name,
        'role_type', r.role_type, 'dashboard_tier', r.dashboard_tier)
        ORDER BY r.name)
      FROM public.sec_user_roles ur
      JOIN public.sec_roles r ON r.id = ur.role_id AND r.status = 'active'
      WHERE ur.user_id = uid AND ur.status = 'active'
    ), '[]'::jsonb),
    'permissions', COALESCE((
      SELECT jsonb_agg(jsonb_build_object('module', up.module_key, 'action', up.action_key))
      FROM public.sec_user_permissions(uid) up WHERE NOT (up.module_key = ANY(ended))
    ), '[]'::jsonb),
    'memberships', public.sec_user_memberships(uid),
    'scopes', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'module', m.key,
        'scope', st.key,
        'values', COALESCE((
          SELECT jsonb_agg(jsonb_build_object('kind', v.value_kind, 'id', v.value_id))
          FROM public.sec_role_scope_values v WHERE v.role_scope_id = rs.id
        ), '[]'::jsonb)))
      FROM public.sec_user_roles ur
      JOIN public.sec_role_scopes rs ON rs.role_id = ur.role_id
      JOIN public.sec_modules m ON m.id = rs.module_id
      JOIN public.sec_scope_types st ON st.id = rs.scope_type_id
      WHERE ur.user_id = uid AND ur.status = 'active'
    ), '[]'::jsonb),
    'routes', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'key', rt.key, 'path', rt.path_pattern, 'match_type', rt.match_type,
        'audience', rt.audience, 'is_protected', rt.is_protected,
        'module', m.key, 'action', p.key, 'priority', rt.priority)
        ORDER BY rt.priority)
      FROM public.sec_routes rt
      LEFT JOIN public.sec_permissions p ON p.id = rt.required_permission_id
      LEFT JOIN public.sec_modules m ON m.id = p.module_id
      WHERE rt.is_active
    ), '[]'::jsonb),
    'navigation', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'key', n.key, 'parent_key', pn.key, 'label', n.label,
        'item_type', n.item_type,
        'href', COALESCE(n.href_override, rt.path_pattern),
        'icon', n.icon_key, 'sort_order', n.sort_order,
        'audience', n.audience, 'admin_only', n.admin_only,
        'module', m.key, 'action', p.key,
        'show_in_sidebar', n.show_in_sidebar,
        'show_in_search', n.show_in_search,
        'keywords', COALESCE(to_jsonb(n.keywords), '[]'::jsonb),
        'allowed', (
          n.required_permission_id IS NULL
          OR is_bypass
          OR (NOT (m.key = ANY(ended)) AND public.sec_has_permission(uid, m.key, p.key))
        ))
        ORDER BY n.sort_order)
      FROM public.sec_navigation_items n
      LEFT JOIN public.sec_navigation_items pn ON pn.id = n.parent_id
      LEFT JOIN public.sec_routes rt ON rt.id = n.route_id
      LEFT JOIN public.sec_permissions p ON p.id = n.required_permission_id
      LEFT JOIN public.sec_modules m ON m.id = p.module_id
      WHERE n.is_active AND (n.show_in_sidebar OR n.show_in_search)
    ), '[]'::jsonb)
  ) INTO result;

  RETURN result;
END;
$function$;
