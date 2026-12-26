-- An application is reached only inside the regulators a member of staff is explicitly authorised for; having no
-- recorded responsibility, or covering its sector, never crosses regulators. Super Administrators, applicants and
-- institution users are unchanged. No role permission is granted or removed.

-- Regulators one person is explicitly authorised for, for one area of work: their own regulator, an active responsibility
-- for that area (or for every area), and a role limited to named regulators.
CREATE OR REPLACE FUNCTION public.staff_application_regulators(_user uuid,_area text DEFAULT 'licensing') RETURNS uuid[]
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT COALESCE(array_agg(DISTINCT x.r),'{}'::uuid[]) FROM (
  SELECT p.regulator_id r FROM public.profiles p WHERE p.id=_user AND p.regulator_id IS NOT NULL
  UNION SELECT sp.regulator_id FROM public.staff_portfolios sp LEFT JOIN public.regulatory_functions f ON f.id=sp.regulatory_function_id
   WHERE sp.user_id=_user AND sp.regulator_id IS NOT NULL AND sp.status='active' AND sp.effective_from<=now() AND (sp.effective_to IS NULL OR sp.effective_to>now())
     AND (_area='finance' OR sp.regulatory_function_id IS NULL OR f.module_key='license_management' OR (_area='fit_and_proper' AND f.module_key='fit_and_proper'))
  UNION SELECT v.value_id FROM public.sec_user_roles ur JOIN public.sec_roles ro ON ro.id=ur.role_id AND COALESCE(ro.status,'active')='active'
    JOIN public.sec_role_scopes rs ON rs.role_id=ro.id JOIN public.sec_modules m ON m.id=rs.module_id JOIN public.sec_scope_types st ON st.id=rs.scope_type_id AND st.key='regulator'
    JOIN public.sec_role_scope_values v ON v.role_scope_id=rs.id AND v.value_id IS NOT NULL
   WHERE ur.user_id=_user AND COALESCE(ur.status,'active')='active' AND (ur.effective_from IS NULL OR ur.effective_from<=now()) AND (ur.effective_until IS NULL OR ur.effective_until>=now())
     AND m.key=CASE _area WHEN 'finance' THEN 'fee_management' WHEN 'fit_and_proper' THEN 'fit_and_proper' ELSE 'application_management' END
 ) x $f$;
REVOKE ALL ON FUNCTION public.staff_application_regulators(uuid,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.staff_application_regulators(uuid,text) TO service_role;

-- The regulator an application belongs to, read from its own records only and never written back. When its forms or its
-- workflow name more than one regulator it stays unknown.
CREATE OR REPLACE FUNCTION public.application_responsibility_scope(_application_id uuid, OUT regulator_id uuid, OUT sector_id uuid, OUT sub_sector_id uuid, OUT entity_id uuid)
 RETURNS record
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(a.regulator_id,lic.regulator_id,(SELECT s.regulator_id FROM public.sectors s WHERE s.id=COALESCE(public.safe_uuid(a.data->>'sector_id'),lic.sector_id,l.sector_id)),
         (SELECT CASE WHEN count(DISTINCT t.regulator_id)=1 THEN min(t.regulator_id::text)::uuid END FROM public.form_versions fv JOIN public.form_templates t ON t.id=fv.template_id
           WHERE t.regulator_id IS NOT NULL AND (fv.id=a.form_version_id OR fv.id IN (SELECT q.version_id FROM public.application_form_versions q WHERE q.application_id=a.id AND q.status='active'))),
         (SELECT w.regulator_id FROM public.approval_workflows w WHERE w.id=a.workflow_id)),
         COALESCE(public.safe_uuid(a.data->>'sector_id'),lic.sector_id,l.sector_id),
         COALESCE(public.safe_uuid(a.data->>'sub_sector_id'),lic.sub_sector_id,l.sub_sector_id),
         COALESCE(a.entity_id,l.id)
    FROM public.applications a LEFT JOIN public.licenses lic ON lic.application_id=a.id LEFT JOIN public.licensees l ON l.id=public.entity_for_license(lic.id)
   WHERE a.id=_application_id ORDER BY lic.created_at DESC NULLS LAST,lic.id LIMIT 1;
$function$;

-- One rule, for the area of work the reader acts in (licensing, finance, fit and proper).
CREATE OR REPLACE FUNCTION public.application_within_responsibility_for(_user uuid,_application_id uuid,_area text) RETURNS boolean
 LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
DECLARE s record; own uuid; fn uuid;
BEGIN
 IF _user IS NULL THEN RETURN false; END IF;
 IF public.is_super_admin(_user) OR NOT public.is_internal_staff(_user) THEN RETURN true; END IF;
 SELECT applicant_id INTO own FROM public.applications WHERE id=_application_id;
 IF NOT FOUND THEN RETURN false; END IF;
 IF own=_user THEN RETURN true; END IF;
 -- A person who is staff and also an institution user keeps only their institution's own applications beyond the staff rule.
 IF public.has_external_role(_user) AND public.external_can_access_application(_user,_application_id,'can_view') THEN RETURN true; END IF;
 SELECT * INTO s FROM public.application_responsibility_scope(_application_id);
 -- An application whose regulator cannot be established is open to a Super Administrator only.
 IF s.regulator_id IS NULL OR NOT (s.regulator_id=ANY(public.staff_application_regulators(_user,_area))) THEN RETURN false; END IF;
 fn:=(SELECT id FROM public.regulatory_functions WHERE module_key='license_management' AND status='active');
 IF fn IS NULL THEN RETURN false; END IF;
 -- No recorded responsibility: the role's existing access, inside the regulator checked above.
 IF NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=fn) AND public.staff_portfolio_started(p)) THEN RETURN true; END IF;
 IF s.sector_id IS NULL AND NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user AND p.status='active' AND p.coverage_mode='all' AND p.effective_from<=now() AND (p.effective_to IS NULL OR p.effective_to>now()) AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=fn) AND p.regulator_id=s.regulator_id) THEN RETURN false; END IF;
 RETURN public.staff_portfolio_allows(_user,s.regulator_id,fn,s.sector_id,s.sub_sector_id,s.entity_id);
END $f$;
CREATE OR REPLACE FUNCTION public.application_within_responsibility(_user uuid,_application_id uuid) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$ SELECT public.application_within_responsibility_for(_user,_application_id,'licensing') $f$;
CREATE OR REPLACE FUNCTION public.application_finance_within_responsibility(_user uuid,_application_id uuid) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$ SELECT _application_id IS NULL OR public.application_within_responsibility_for(_user,_application_id,'finance') $f$;
CREATE OR REPLACE FUNCTION public.application_fp_within_responsibility(_user uuid,_application_id uuid) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$ SELECT _application_id IS NULL OR public.application_within_responsibility_for(_user,_application_id,'fit_and_proper') $f$;
-- Any area the person genuinely works in; used only by the last-resort write guard, after each command's own check.
CREATE OR REPLACE FUNCTION public.application_within_any_responsibility(_user uuid,_application_id uuid) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT public.application_within_responsibility_for(_user,_application_id,'licensing')
  OR (public.has_permission(_user,'fee_management','verify_payment') AND public.application_within_responsibility_for(_user,_application_id,'finance'))
  OR (public.has_permission(_user,'fit_and_proper_initiation','initiate_assessment') AND public.application_within_responsibility_for(_user,_application_id,'fit_and_proper')) $f$;
REVOKE ALL ON FUNCTION public.application_within_responsibility_for(uuid,uuid,text),public.application_finance_within_responsibility(uuid,uuid),public.application_fp_within_responsibility(uuid,uuid),public.application_within_any_responsibility(uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.application_within_responsibility_for(uuid,uuid,text),public.application_finance_within_responsibility(uuid,uuid),public.application_fp_within_responsibility(uuid,uuid),public.application_within_any_responsibility(uuid,uuid) TO authenticated,service_role;

-- Lists: a Super Administrator reads everything. Staff without a recorded licensing responsibility read whole regulators in one
-- step (kept fast); everyone else is checked application by application.
CREATE OR REPLACE FUNCTION public.application_read_all(_user uuid) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$ SELECT _user IS NOT NULL AND public.is_super_admin(_user) $f$;
CREATE OR REPLACE FUNCTION public.application_read_regulators(_user uuid) RETURNS uuid[]
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT CASE WHEN _user IS NOT NULL AND public.is_internal_staff(_user) AND NOT public.has_external_role(_user)
   AND (public.has_permission(_user,'application_management','view') OR public.has_permission(_user,'application_management','view_all_entities'))
   AND NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=(SELECT id FROM public.regulatory_functions WHERE module_key='license_management')) AND public.staff_portfolio_started(p))
  THEN public.staff_application_regulators(_user,'licensing') END $f$;
REVOKE ALL ON FUNCTION public.application_read_regulators(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.application_read_regulators(uuid) TO authenticated,service_role;
DROP POLICY IF EXISTS applications_read ON public.applications;
CREATE POLICY applications_read ON public.applications FOR SELECT TO authenticated USING (
 (SELECT public.application_read_all((SELECT auth.uid())))
 OR regulator_id=ANY((SELECT public.application_read_regulators((SELECT auth.uid())))::uuid[])
 OR ((regulator_id IS NULL OR applicant_id=(SELECT auth.uid()) OR (SELECT public.application_read_regulators((SELECT auth.uid()))) IS NULL) AND public.can_read_application((SELECT auth.uid()),id)));

CREATE OR REPLACE FUNCTION public.application_assignee_eligible(_user uuid, _application_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.regulatory_staff_identity_ok(_user)
     AND (public.has_permission(_user,'application_management','edit') OR public.has_permission(_user,'application_management','workflow_action'))
     AND public.application_within_responsibility(_user,_application_id);
$function$;

CREATE OR REPLACE FUNCTION public.application_file_within_responsibility(_user uuid, _name text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT CASE WHEN public.is_super_admin(_user) OR NOT public.is_internal_staff(_user) THEN true ELSE NOT EXISTS(
    SELECT 1 FROM (
      SELECT d.entity_id::text AS id FROM public.documents d WHERE d.file_path=_name AND lower(COALESCE(d.entity_type,'')) IN ('application','pre_application','post_application','pre_license_application','post_license_application','form_submission')
      UNION ALL SELECT f.entity_id::text FROM public.file_uploads f WHERE f.file_path=_name AND lower(COALESCE(f.entity_type,'')) IN ('application','pre_application','post_application','pre_license_application','post_license_application','form_submission')
      UNION ALL SELECT split_part(_name,'/',2) WHERE split_part(_name,'/',1)='applications'
    ) x WHERE NOT public.application_link_within_responsibility(_user,public.safe_uuid(x.id))) END;
$function$;

CREATE OR REPLACE FUNCTION public.application_responsibility_write_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE i uuid; r jsonb:=CASE WHEN TG_OP='INSERT' THEN to_jsonb(NEW) ELSE to_jsonb(OLD) END;
BEGIN
 i:=CASE WHEN TG_TABLE_NAME='applications' THEN r->>'id' ELSE r->>'application_id' END::uuid;
 IF auth.uid() IS NOT NULL AND public.is_internal_staff(auth.uid()) AND EXISTS(SELECT 1 FROM public.applications a WHERE a.id=i) AND NOT public.application_within_any_responsibility(auth.uid(),i) THEN
  RAISE EXCEPTION 'Application is outside your responsibility.' USING ERRCODE='42501';
 END IF;
 IF TG_OP='DELETE' THEN RETURN OLD; END IF;
 RETURN NEW;
END $function$;

CREATE OR REPLACE FUNCTION public.staff_responsibility_open_work(_user uuid, _function_id uuid, _regulator_id uuid, _kind text, _sector_id uuid, _sub_sector_id uuid, _entity_id uuid)
 RETURNS TABLE(work_type text, record_id uuid, reference text, assigned boolean, regulator_id uuid, sector_id uuid, sub_sector_id uuid, entity_id uuid)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE k text:=(SELECT key FROM public.regulatory_functions WHERE id=_function_id);
BEGIN
 RETURN QUERY
 WITH raw AS (
   SELECT 'APPLICATION'::text wt,a.id rid,a.application_number::text ref,a.assigned_to=_user mine,s.regulator_id r,s.sector_id se,s.sub_sector_id su,s.entity_id e
     FROM public.applications a CROSS JOIN LATERAL public.application_responsibility_scope(a.id) s
    WHERE k='licensing' AND s.regulator_id IS NOT NULL AND a.status NOT IN ('draft','approved','rejected','cancelled','withdrawn','closed')
   UNION ALL
   SELECT 'REGISTRATION',g.id,COALESCE(g.registration_number,g.registration_reference,'Registration '||left(g.id::text,8))::text,false,sx.regulator_id,g.sector_id,NULL::uuid,NULL::uuid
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
END $function$;

CREATE OR REPLACE FUNCTION public.applications_needing_reassignment()
 RETURNS TABLE(application_id uuid, application_number text, assigned_to uuid, assigned_name text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
 IF auth.uid() IS NULL OR NOT public.has_permission(auth.uid(),'application_management','edit') THEN RETURN; END IF;
 RETURN QUERY SELECT a.id,a.application_number::text,a.assigned_to,COALESCE(p.full_name,p.email,'Unknown') FROM public.applications a LEFT JOIN public.profiles p ON p.id=a.assigned_to
  WHERE a.assigned_to IS NOT NULL AND a.status NOT IN ('draft','approved','rejected','cancelled','withdrawn','closed')
    AND NOT public.application_assignee_eligible(a.assigned_to,a.id) AND public.can_read_application(auth.uid(),a.id)
  UNION ALL
  -- No regulator can be established: nobody but a Super Administrator can open it, so it is listed for them to resolve.
  SELECT a.id,a.application_number::text,NULL::uuid,NULL::text FROM public.applications a CROSS JOIN LATERAL public.application_responsibility_scope(a.id) s
   WHERE public.is_super_admin(auth.uid()) AND a.regulator_id IS NULL AND s.regulator_id IS NULL AND a.status NOT IN ('draft','approved','rejected','cancelled','withdrawn','closed')
  LIMIT 200;
END $function$;

CREATE OR REPLACE FUNCTION public.payment_finance_can_read(_uid uuid, _payment_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _uid IS NOT NULL
     AND public.has_permission(_uid, 'fee_management', 'verify_payment')
     AND NOT EXISTS (SELECT 1 FROM public.payments pr WHERE pr.id=_payment_id AND pr.application_id IS NOT NULL AND NOT public.application_finance_within_responsibility(_uid,pr.application_id))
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

CREATE OR REPLACE FUNCTION public.fee_can_view_application_finance(_uid uuid, _application_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _uid IS NOT NULL AND (
    (public.is_internal_staff_user(_uid) AND (_application_id IS NULL OR public.application_finance_within_responsibility(_uid,_application_id)))
    OR EXISTS (SELECT 1 FROM public.applications a
                WHERE a.id = _application_id AND a.applicant_id = _uid)
    OR public.external_can_access_application(_uid, _application_id, 'view')
  );
$function$;

CREATE OR REPLACE FUNCTION public.fee_can_view_payment(_uid uuid, _payment_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _uid IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.payments p
     WHERE p.id = _payment_id
       AND (
         (public.is_internal_staff_user(_uid) AND public.application_finance_within_responsibility(_uid,p.application_id))
         OR p.user_id = _uid
         OR (p.application_id IS NOT NULL
             AND public.fee_can_view_application_finance(_uid, p.application_id))
         OR public.external_can_access_payment(_uid, _payment_id, 'can_view_status')
       )
  )
$function$;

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
       AND public.application_fp_within_responsibility(_user,a.id)
       AND (public.is_super_admin(_user)
            OR public.can_read_application(_user, a.id)
            OR (public.has_permission(_user,'fit_and_proper_initiation','initiate_assessment')
                AND a.regulator_id IS NOT NULL
                AND a.regulator_id = ANY (public.staff_application_regulators(_user,'fit_and_proper')))));
$function$;

CREATE OR REPLACE FUNCTION public.fee_arrears_report(_regulator_id uuid DEFAULT NULL::uuid, _as_of date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_sa boolean := public.is_super_admin(auth.uid());
  v_regs uuid[] := public.sec_user_regulators(auth.uid());
  v_as_of date := COALESCE(_as_of, CURRENT_DATE);
  v_out jsonb;
BEGIN
  IF v_uid IS NULL OR NOT (v_sa OR ((public.has_permission(v_uid,'fee_management','view')
                                     OR public.has_permission(v_uid,'fee_management','edit'))
                                    AND cardinality(v_regs) > 0)) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF _regulator_id IS NOT NULL AND NOT v_sa AND NOT (_regulator_id = ANY (v_regs)) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF v_as_of > CURRENT_DATE THEN
    RAISE EXCEPTION 'INVALID_AS_OF_DATE' USING ERRCODE='22023';
  END IF;

  WITH scoped AS (
    SELECT fa.id, fa.assessment_number, upper(fa.currency) AS currency, fa.assessed_total, fa.assessed_at,
           COALESCE(fa.request_kind, 'INITIAL') AS request_kind, fa.matter_kind,
           a.id AS application_id, a.application_number, a.status AS application_status,
           a.regulator_id, rg.name AS regulator_name, a.entity_id,
           COALESCE(NULLIF(btrim(le.name),''), NULLIF(btrim(pl.entity_name),''), NULLIF(btrim(pl.full_name),''), NULLIF(btrim(pr.full_name),''), NULLIF(btrim(pr.email),''), 'Not recorded') AS party_name,
           ((fa.assessed_at AT TIME ZONE 'UTC')::date
              + COALESCE((SELECT max(b.due_days) FROM public.fee_assessment_lines l
                            JOIN public.license_fee_bindings b ON b.id = l.binding_id
                           WHERE l.assessment_id = fa.id), 0)) AS due_date,
           COALESCE((SELECT ROUND(GREATEST(sum(l.amount),0),2) FROM public.fee_ledger_entries l
                      WHERE l.assessment_id = fa.id
                        AND (l.created_at AT TIME ZONE 'UTC')::date <= v_as_of), 0) AS outstanding,
           COALESCE((SELECT ROUND(sum(p.amount),2) FROM public.payments p
                      WHERE p.application_id = a.id AND p.status = 'pending_verification'), 0) AS awaiting_finance
      FROM public.fee_assessments fa
      JOIN public.applications a ON a.id = fa.application_id
      LEFT JOIN public.regulators rg ON rg.id = a.regulator_id
      LEFT JOIN public.licensees le ON le.id = a.entity_id
      LEFT JOIN public.profiles pr ON pr.id = a.applicant_id
      LEFT JOIN public.pre_license_users pl ON pl.id = a.applicant_id
     WHERE fa.status <> 'VOID'
       AND (fa.assessed_at AT TIME ZONE 'UTC')::date <= v_as_of
       AND (_regulator_id IS NULL OR a.regulator_id = _regulator_id)
       AND (v_sa OR (a.regulator_id = ANY (v_regs) AND public.application_finance_within_responsibility(v_uid,a.id)))
  ), unpaid AS (
    SELECT s.*, (v_as_of - s.due_date) AS days_overdue,
           public.fee_age_bucket(v_as_of - s.due_date) AS bucket
      FROM scoped s WHERE s.outstanding > 0
  ), open_items AS (
    SELECT * FROM unpaid WHERE lower(COALESCE(application_status,'')) NOT IN ('cancelled','withdrawn','rejected')
  ), alloc AS (
    -- Scope follows the application's regulator; the stamped regulator is used only when the
    -- allocation has no application, so a record moved between regulators never shows twice.
    SELECT COALESCE(ap.regulator_id, al.regulator_id) AS regulator_id, upper(al.currency) AS currency,
           al.amount, al.base_amount, al.base_currency, al.reporting_amount, al.reporting_currency,
           -- Money paid back out of this payment for this fee, up to the position date.
           LEAST(al.amount, COALESCE((SELECT sum(l.amount) FROM public.fee_ledger_entries l
                      WHERE l.entry_type = 'REFUND' AND l.payment_id = al.payment_id
                        AND l.assessment_id = al.assessment_id
                        AND (l.created_at AT TIME ZONE 'UTC')::date <= v_as_of), 0)) AS refunded
      FROM public.fee_payment_allocations al
      LEFT JOIN public.fee_assessments fa ON fa.id = al.assessment_id
      LEFT JOIN public.applications ap ON ap.id = fa.application_id
     WHERE al.reversed_at IS NULL
       AND (al.allocated_at AT TIME ZONE 'UTC')::date <= v_as_of
       AND (_regulator_id IS NULL OR COALESCE(ap.regulator_id, al.regulator_id) = _regulator_id)
       AND (v_sa OR (COALESCE(ap.regulator_id, al.regulator_id) = ANY (v_regs) AND public.application_finance_within_responsibility(v_uid,ap.id)))
  )
  SELECT jsonb_build_object(
    'as_of', v_as_of,
    'generated_at', now(),
    'row_count', (SELECT count(*) FROM open_items),
    'excluded_closed', (SELECT count(*) FROM unpaid) - (SELECT count(*) FROM open_items),
    'rows', COALESCE((SELECT jsonb_agg(to_jsonb(r) ORDER BY r.days_overdue DESC, r.assessment_number)
                        FROM (SELECT o.id AS assessment_id, o.assessment_number, o.application_id, o.application_number,
                                     o.application_status, o.request_kind, o.matter_kind, o.regulator_name,
                                     o.party_name, o.entity_id, o.currency, o.assessed_total, o.outstanding,
                                     o.awaiting_finance, o.assessed_at, o.due_date, o.days_overdue, o.bucket
                                FROM open_items o ORDER BY o.days_overdue DESC, o.assessment_number LIMIT 500) r), '[]'::jsonb),
    'totals_by_currency', COALESCE((SELECT jsonb_agg(to_jsonb(t) ORDER BY t.currency)
                        FROM (SELECT o.currency, count(*) AS assessments, ROUND(sum(o.outstanding),2) AS outstanding,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'CURRENT'),0),2) AS current,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'D1_30'),0),2) AS d1_30,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'D31_60'),0),2) AS d31_60,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'D61_90'),0),2) AS d61_90,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'D90_PLUS'),0),2) AS d90_plus
                                FROM open_items o GROUP BY o.currency) t), '[]'::jsonb),
    'balances_by_party', COALESCE((SELECT jsonb_agg(to_jsonb(b) ORDER BY b.outstanding DESC, b.party_name)
                        FROM (SELECT o.party_name, o.entity_id, o.regulator_name, o.currency, count(*) AS assessments,
                                     ROUND(sum(o.outstanding),2) AS outstanding, max(o.days_overdue) AS oldest_days_overdue
                                FROM open_items o GROUP BY o.party_name, o.entity_id, o.regulator_name, o.currency
                               ORDER BY sum(o.outstanding) DESC LIMIT 200) b), '[]'::jsonb),
    'collections', COALESCE((SELECT jsonb_agg(to_jsonb(c) ORDER BY c.regulator_name, c.currency)
                        FROM (SELECT COALESCE(rg.name,'Not recorded') AS regulator_name, x.currency,
                                     count(*) AS allocations, ROUND(sum(x.amount),2) AS collected,
                                     ROUND(COALESCE(sum(x.refunded),0),2) AS refunded,
                                     ROUND(sum(x.amount) - COALESCE(sum(x.refunded),0),2) AS net_collected,
                                     mc.base_currency, mc.reporting_currency,
                                     ROUND(COALESCE(sum(CASE WHEN x.base_currency = mc.base_currency THEN x.base_amount
                                                             WHEN x.currency = mc.base_currency THEN x.amount END),0),2) AS base_amount,
                                     ROUND(COALESCE(sum(CASE WHEN x.reporting_currency = mc.reporting_currency THEN x.reporting_amount
                                                             WHEN x.currency = mc.reporting_currency THEN x.amount
                                                             WHEN x.base_currency = mc.reporting_currency THEN x.base_amount END),0),2) AS reporting_amount,
                                     count(*) FILTER (WHERE x.reporting_currency IS DISTINCT FROM mc.reporting_currency
                                                        AND x.currency <> mc.reporting_currency
                                                        AND x.base_currency IS DISTINCT FROM mc.reporting_currency) AS unconverted_allocations
                                FROM alloc x
                                LEFT JOIN public.regulators rg ON rg.id = x.regulator_id
                                CROSS JOIN LATERAL public.monetary_config_resolve(x.regulator_id) mc
                               GROUP BY rg.name, x.currency, mc.base_currency, mc.reporting_currency) c), '[]'::jsonb)
  ) INTO v_out;
  RETURN v_out;
END $function$;

CREATE OR REPLACE FUNCTION public.fee_totals_by_currency(_regulator_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(currency text, assessed numeric, collected numeric)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT upper(x.currency), ROUND(sum(x.assessed),2), ROUND(sum(x.collected),2)
    FROM (
      SELECT a.currency, COALESCE(a.assessed_total,0) AS assessed, 0::numeric AS collected, ap.regulator_id, ap.id AS app
        FROM public.fee_assessments a
        JOIN public.applications ap ON ap.id = a.application_id
       WHERE a.status <> 'VOID'
      UNION ALL
      SELECT al.currency, 0::numeric, COALESCE(al.amount,0), COALESCE(ap2.regulator_id, al.regulator_id), ap2.id
        FROM public.fee_payment_allocations al
        LEFT JOIN public.fee_assessments fa2 ON fa2.id = al.assessment_id
        LEFT JOIN public.applications ap2 ON ap2.id = fa2.application_id
       WHERE al.reversed_at IS NULL
    ) x
   WHERE (_regulator_id IS NULL OR x.regulator_id = _regulator_id)
     AND (public.is_super_admin(auth.uid())
          OR ((public.has_permission(auth.uid(),'fee_management','view') OR public.has_permission(auth.uid(),'fee_management','edit'))
              AND x.regulator_id = ANY (public.sec_user_regulators(auth.uid())) AND public.application_finance_within_responsibility(auth.uid(),x.app)))
   GROUP BY 1 ORDER BY 1;
$function$;

CREATE OR REPLACE FUNCTION public.get_form_version_usage_counts(_template_id uuid)
 RETURNS TABLE(version_id uuid, in_progress_count bigint, submitted_response_count bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'UNAUTHORIZED' USING ERRCODE = 'insufficient_privilege';
  END IF;
  IF NOT (public.has_role(v_uid,'super_admin'::app_role)
       OR public.has_role(v_uid,'admin'::app_role)
       OR public.has_role(v_uid,'supervisor'::app_role)
       OR public.has_role(v_uid,'licensing_officer'::app_role)
       OR public.has_role(v_uid,'analyst'::app_role)) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = 'insufficient_privilege';
  END IF;

  RETURN QUERY
  WITH vs AS (
    SELECT id FROM public.form_versions WHERE template_id = _template_id
  ),
  app_counts AS (
    SELECT
      COALESCE(NULLIF(v.k,'')::uuid, a.form_version_id) AS vid,
      count(*)::bigint AS cnt
    FROM public.applications a
    LEFT JOIN LATERAL jsonb_each_text(COALESCE(a.data->'form_version_ids','{}'::jsonb)) v(k, val)
      ON val::uuid IN (SELECT id FROM vs)
    WHERE a.status IN ('draft','in_progress','resubmission_requested','query_raised','submitted')
      AND public.application_within_responsibility(v_uid,a.id)
      AND (
        a.form_version_id IN (SELECT id FROM vs)
        OR val::uuid IN (SELECT id FROM vs)
      )
    GROUP BY 1
  ),
  resp_counts AS (
    SELECT fr.version_id AS vid, count(*)::bigint AS cnt
    FROM public.form_responses fr
    WHERE fr.version_id IN (SELECT id FROM vs)
      AND fr.status = 'submitted'
      AND (lower(COALESCE(fr.entity_type,'')) NOT IN ('application','pre_application','post_application') OR public.application_link_within_responsibility(v_uid,public.safe_uuid(fr.entity_id::text)))
    GROUP BY 1
  )
  SELECT
    vs.id,
    COALESCE((SELECT cnt FROM app_counts WHERE vid = vs.id), 0),
    COALESCE((SELECT cnt FROM resp_counts WHERE vid = vs.id), 0)
  FROM vs;
END;
$function$;

CREATE OR REPLACE FUNCTION public.licensing_provisioning_task_list(_status text DEFAULT NULL::text)
 RETURNS TABLE(id uuid, application_id uuid, application_number text, task_key text, status text, attempts integer, max_attempts integer, last_error text, last_attempt_at timestamp with time zone, next_attempt_at timestamp with time zone, succeeded_at timestamp with time zone, created_at timestamp with time zone, replay_count integer, replayed_at timestamp with time zone, replay_note text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT (public.is_super_admin(auth.uid())
       OR public.has_permission(auth.uid(), 'integration_management', 'view')
       OR public.has_permission(auth.uid(), 'settings', 'view')) THEN
    RAISE EXCEPTION 'not_authorized_provisioning_tasks' USING ERRCODE = '42501';
  END IF;
  RETURN QUERY
  SELECT o.id, o.application_id, a.application_number, o.task_key, o.status, o.attempts, o.max_attempts,
         o.last_error, o.last_attempt_at, o.next_attempt_at, o.succeeded_at, o.created_at,
         o.replay_count, o.replayed_at, o.replay_note
    FROM public.licensing_provisioning_outbox o
    JOIN public.applications a ON a.id = o.application_id
   WHERE (_status IS NULL OR o.status = _status) AND public.application_within_responsibility(auth.uid(),o.application_id)
   ORDER BY (o.status = 'succeeded'), o.updated_at DESC, o.id
   LIMIT 500;
END; $function$;

CREATE OR REPLACE FUNCTION public.workflow_notification_emit(_entity_type text, _entity_id uuid, _title text, _message text, _type text DEFAULT 'workflow'::text, _route text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_actor uuid := auth.uid();
  v_recipient uuid;
  v_id uuid;
BEGIN
  IF v_actor IS NULL THEN RAISE EXCEPTION 'not_authenticated'; END IF;
  IF NOT public.has_permission(v_actor, 'workflow_management', 'workflow_action') THEN
    RAISE EXCEPTION 'not_authorised_to_notify_on_workflow';
  END IF;
  IF NULLIF(btrim(COALESCE(_title,'')),'') IS NULL THEN RAISE EXCEPTION 'title_required'; END IF;

  IF _entity_type = 'application' THEN
    PERFORM public.application_responsibility_require(_entity_id);
    SELECT a.applicant_id INTO v_recipient FROM public.applications a WHERE a.id = _entity_id;
  ELSE
    RAISE EXCEPTION 'unsupported_record_type';
  END IF;

  IF v_recipient IS NULL THEN
    RETURN NULL;  -- nothing to notify; never fabricate a recipient
  END IF;

  INSERT INTO public.notifications (
    user_id, title, message, type, channel, entity_type, entity_id, source_route)
  VALUES (v_recipient, _title, _message, COALESCE(_type,'workflow'), 'in_app',
          _entity_type, _entity_id, _route)
  RETURNING id INTO v_id;
  RETURN v_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.application_workflow_resolve(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app record;
  v_phase text;
  v_types text[];
  v_match record;
BEGIN
  PERFORM public.application_responsibility_require(_application_id);
  SELECT a.id, a.license_type, a.regulator_id, a.data,
         NULLIF(a.data->>'sector_id','')::uuid AS sector_id,
         NULLIF(a.data->>'sub_sector_id','')::uuid AS sub_sector_id,
         NULLIF(a.data->>'category_id','')::uuid AS category_id,
         NULLIF(a.data->>'service_id','') AS service_id
    INTO v_app FROM public.applications a WHERE a.id = _application_id;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('state','NOT_FOUND','workflow_id',NULL);
  END IF;

  v_phase := CASE WHEN public.application_is_initial_licence(_application_id)
                  THEN 'initial_licensing' ELSE 'post_licensing' END;

  SELECT array_agg(entity_type) INTO v_types
    FROM public.application_workflow_vocabulary WHERE phase = v_phase;

  SELECT w.id, w.name, w.entity_type,
         (CASE WHEN w.service_id IS NOT NULL THEN 16 ELSE 0 END
          + CASE WHEN w.category_id IS NOT NULL THEN 8 ELSE 0 END
          + CASE WHEN w.sub_sector_id IS NOT NULL THEN 4 ELSE 0 END
          + CASE WHEN w.sector_id IS NOT NULL THEN 2 ELSE 0 END
          + CASE WHEN w.license_type IS NOT NULL THEN 1 ELSE 0 END) AS specificity
    INTO v_match
    FROM public.approval_workflows w
   WHERE w.is_active = true
     AND w.retired_at IS NULL
     AND w.entity_type = ANY (v_types)
     AND (w.regulator_id IS NULL OR v_app.regulator_id IS NULL OR w.regulator_id = v_app.regulator_id)
     AND (w.service_id IS NULL OR w.service_id::text = v_app.service_id)
     AND (w.category_id IS NULL OR w.category_id = v_app.category_id)
     AND (w.sub_sector_id IS NULL OR w.sub_sector_id = v_app.sub_sector_id)
     AND (w.sector_id IS NULL OR w.sector_id = v_app.sector_id)
     AND (w.license_type IS NULL OR lower(w.license_type) = lower(COALESCE(v_app.license_type,'')))
     AND EXISTS (SELECT 1 FROM public.approval_steps s WHERE s.workflow_id = w.id)
   ORDER BY specificity DESC, w.updated_at DESC NULLS LAST
   LIMIT 1;

  IF v_match.id IS NULL THEN
    RETURN jsonb_build_object(
      'state','BUSINESS_CONFIGURATION_REQUIRED',
      'phase', v_phase,
      'workflow_id', NULL,
      'reason','No active approval workflow with steps matches this application');
  END IF;

  RETURN jsonb_build_object(
    'state','RESOLVED',
    'phase', v_phase,
    'workflow_id', v_match.id,
    'workflow_name', v_match.name,
    'configured_entity_type', v_match.entity_type,
    'instance_entity_type', 'application',
    'specificity', v_match.specificity);
END $function$;

CREATE OR REPLACE FUNCTION public.payment_finance_decide(_payment_id uuid, _decision text, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  p public.payments; v_prev public.payments;
  v_app record; v_reg uuid; v_settled boolean; v_cur text; v_reason text := NULLIF(btrim(COALESCE(_reason,'')),'');
  v_proofs int; v_invoice jsonb; v_prov jsonb; v_ref text; v_route text; v_payload jsonb; v_receipt text;
  v_can boolean;
BEGIN
  SELECT NULL::uuid AS id, NULL::text AS status, NULL::uuid AS regulator_id, NULL::text AS application_number,
         NULL::uuid AS applicant_id, NULL::text AS request_kind INTO v_app;
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'code','UNAUTHORIZED','message','You must be signed in.');
  END IF;
  IF _decision IS NULL OR _decision NOT IN ('verify','not_received','flag_discrepancy') THEN
    RETURN jsonb_build_object('ok', false, 'code','INVALID','message','Choose Verify Payment or Mark as Not Received.');
  END IF;

  SELECT * INTO p FROM public.payments WHERE id = _payment_id FOR UPDATE;
  IF p.id IS NOT NULL AND p.application_id IS NOT NULL THEN
    SELECT a.id, a.status, a.regulator_id, a.application_number, a.applicant_id, a.request_kind
      INTO v_app FROM public.applications a WHERE a.id = p.application_id;
    v_reg := v_app.regulator_id;
  ELSIF p.id IS NOT NULL AND p.subject_type = 'enforcement_penalty' THEN
    SELECT ea.penalty_regulator_id INTO v_reg FROM public.enforcement_actions ea WHERE ea.id = p.subject_id;
  END IF;

  -- Regulator-scoped Finance authority; unknown and out-of-scope payments are refused identically.
  v_can := public.is_super_admin(v_uid)
        OR (public.has_permission(v_uid, 'fee_management', 'verify_payment')
            AND v_reg IS NOT NULL
            AND public.sec_actor_covers_regulators(v_uid, ARRAY[v_reg])
            AND public.application_finance_within_responsibility(v_uid, p.application_id));
  IF p.id IS NULL OR NOT v_can THEN
    RETURN jsonb_build_object('ok', false, 'code','FORBIDDEN','message','You are not authorised to verify this payment.');
  END IF;
  IF p.user_id = v_uid THEN
    RETURN jsonb_build_object('ok', false, 'code','SELF_VERIFICATION','message','A payment cannot be verified by the person who made it.');
  END IF;

  v_settled := lower(COALESCE(p.status,'')) IN ('success','completed','paid','verified','held_duplicate');
  v_cur := COALESCE(p.finance_status,
                    CASE WHEN v_settled OR p.status = 'pending_verification' THEN 'pending' END);
  v_ref := COALESCE(NULLIF(p.receipt_number,''), p.transaction_ref, v_app.application_number);
  v_route := CASE WHEN p.application_id IS NULL THEN '/payments/' || p.id ELSE '/applications/' || p.application_id END;

  -- Repeats return the stored outcome: no second receipt, notice or institution.
  IF p.finance_status = 'verified' AND _decision = 'verify' THEN
    IF v_app.id IS NOT NULL AND v_app.status = 'approved' AND COALESCE(v_app.request_kind,'INITIAL') <> 'POST_LICENSE'
       AND NOT EXISTS (SELECT 1 FROM public.licenses l WHERE l.application_id = v_app.id) THEN
      BEGIN
        v_prov := public.provision_application_entity(v_app.id);
        IF COALESCE((v_prov->>'success')::boolean, false) THEN PERFORM public.licensing_provisioning_enqueue(v_app.id); END IF;
      EXCEPTION WHEN OTHERS THEN
        v_prov := jsonb_build_object('success', false, 'code', 'PROVISION_FAILED', 'detail', SQLERRM);
      END;
    END IF;
    RETURN jsonb_build_object('ok', true, 'idempotent', true, 'payment_id', p.id, 'finance_status', p.finance_status,
      'status', p.status, 'decided_at', p.finance_decided_at, 'provision', v_prov);
  END IF;
  IF p.finance_status = 'not_received' AND _decision = 'not_received' THEN
    RETURN jsonb_build_object('ok', true, 'idempotent', true, 'payment_id', p.id, 'finance_status', p.finance_status,
      'status', p.status, 'decided_at', p.finance_decided_at);
  END IF;
  IF p.finance_status = 'under_reconciliation' AND _decision = 'flag_discrepancy' THEN
    RETURN jsonb_build_object('ok', true, 'idempotent', true, 'payment_id', p.id, 'finance_status', p.finance_status,
      'status', p.status, 'decided_at', p.finance_decided_at);
  END IF;
  IF p.finance_status IN ('verified','not_received') THEN
    RETURN jsonb_build_object('ok', false, 'code','ALREADY_DECIDED', 'finance_status', p.finance_status,
      'message','Finance has already decided this payment.');
  END IF;
  IF v_cur IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'code','INVALID_STATE',
      'message','This payment is not ready for Finance review.');
  END IF;

  v_prev := p;

  IF _decision = 'verify' THEN
    IF p.status = 'pending_verification' THEN
      SELECT count(*) INTO v_proofs FROM public.payment_attachments WHERE payment_id = p.id;
      IF v_proofs = 0 THEN
        RETURN jsonb_build_object('ok', false, 'code','PROOF_REQUIRED',
          'message','Proof of payment must be attached before this payment can be verified.');
      END IF;
      BEGIN
        UPDATE public.payments
           SET finance_status = 'verified', finance_decided_by = v_uid, finance_decided_at = now(), finance_reason = v_reason,
               status = 'completed', verification_status = 'approved', paid_at = COALESCE(paid_at, now()),
               verified_by = v_uid, verified_at = now()
         WHERE id = p.id RETURNING * INTO p;
      EXCEPTION WHEN unique_violation THEN
        RETURN jsonb_build_object('ok', false, 'code','ALREADY_SETTLED',
          'message','Another payment has already settled this application. This declaration cannot also be verified.');
      END;
    ELSIF p.status = 'held_duplicate' THEN
      RETURN jsonb_build_object('ok', false, 'code','HELD_DUPLICATE',
        'message','This payment was received after another payment had settled the application. It is held for reconciliation and cannot be verified against this fee.');
    ELSIF v_settled THEN
      IF NOT public.payment_satisfies_requirement(p.payment_method, p.created_at) THEN
        RETURN jsonb_build_object('ok', false, 'code','SIMULATED_NOT_ACCEPTED',
          'message','A simulated payment cannot be verified as money received.');
      END IF;
      UPDATE public.payments
         SET finance_status = 'verified', finance_decided_by = v_uid, finance_decided_at = now(), finance_reason = v_reason,
             verified_by = COALESCE(verified_by, v_uid), verified_at = COALESCE(verified_at, now())
       WHERE id = p.id RETURNING * INTO p;
    ELSE
      RETURN jsonb_build_object('ok', false, 'code','INVALID_STATE','message','This payment is not ready for Finance review.');
    END IF;

    BEGIN
      v_invoice := public.issue_payment_invoice(p.id, NULL, 0);
    EXCEPTION WHEN OTHERS THEN
      v_invoice := jsonb_build_object('ok', false, 'code', 'NO_RECEIPT');
    END;
    SELECT receipt_number INTO v_receipt FROM public.payment_receipts WHERE payment_id = p.id AND voided_at IS NULL ORDER BY created_at LIMIT 1;

  ELSIF _decision = 'not_received' THEN
    IF v_reason IS NULL OR length(v_reason) < 10 THEN
      RETURN jsonb_build_object('ok', false, 'code','REASON_REQUIRED','message','Give a reason of at least 10 characters.');
    END IF;
    IF p.status <> 'pending_verification' THEN
      RETURN jsonb_build_object('ok', false, 'code','CONFIRMED_PAYMENT_PRESERVED',
        'message','A payment that has been confirmed as received cannot be marked as not received. Hold it for reconciliation instead.');
    END IF;
    UPDATE public.payments
       SET finance_status = 'not_received', finance_decided_by = v_uid, finance_decided_at = now(), finance_reason = v_reason,
           status = 'not_received', verification_status = 'rejected', verified_by = v_uid, verified_at = now()
     WHERE id = p.id RETURNING * INTO p;
    -- The fee stays outstanding; the reference is released so the payer can declare again.
    DELETE FROM public.fee_payment_references WHERE payment_id = p.id;

  ELSE -- flag_discrepancy
    IF v_reason IS NULL OR length(v_reason) < 10 THEN
      RETURN jsonb_build_object('ok', false, 'code','REASON_REQUIRED','message','Give a reason of at least 10 characters.');
    END IF;
    IF NOT v_settled THEN
      RETURN jsonb_build_object('ok', false, 'code','INVALID_STATE',
        'message','Only a payment already confirmed as received can be held for reconciliation.');
    END IF;
    UPDATE public.payments
       SET finance_status = 'under_reconciliation', finance_decided_by = v_uid, finance_decided_at = now(), finance_reason = v_reason
     WHERE id = p.id RETURNING * INTO p;
  END IF;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (v_uid,
          CASE _decision WHEN 'verify' THEN 'payment_finance_verified'
                         WHEN 'not_received' THEN 'payment_finance_not_received'
                         ELSE 'payment_finance_reconciliation_hold' END,
          'payment', p.id::text,
          jsonb_build_object('status', v_prev.status, 'finance_status', v_prev.finance_status, 'gateway_status', v_prev.gateway_status),
          jsonb_build_object('status', p.status, 'finance_status', p.finance_status, 'gateway_status', p.gateway_status,
                             'reason', v_reason, 'application_id', p.application_id, 'regulator_id', v_reg,
                             'amount', p.amount, 'currency', p.currency, 'receipt_number', v_receipt));

  IF _decision IN ('verify','not_received') THEN
    v_payload := jsonb_build_object(
      'application_number', COALESCE(v_app.application_number, ''), 'application_id', p.application_id,
      'amount', p.amount, 'currency', p.currency,
      'payment_reference', COALESCE(p.transaction_ref, ''), 'receipt_number', COALESCE(v_receipt, ''),
      'payment_method', COALESCE(NULLIF(replace(COALESCE(p.offline_method, p.payment_method, ''), '_', ' '), ''), 'payment'),
      'reason', COALESCE(v_reason, ''), 'payer_user_id', p.user_id, 'applicant_id', COALESCE(v_app.applicant_id, p.user_id));
    PERFORM public.notif_enqueue(
      CASE _decision WHEN 'verify' THEN 'payment.finance_verified' ELSE 'payment.finance_not_received' END,
      'payment', p.id, v_ref, v_route, v_payload, 'finance_decision');
  END IF;

  -- Institution creation: approval AND full Finance verification, in either order, exactly once.
  IF _decision = 'verify' AND v_app.id IS NOT NULL AND v_app.status = 'approved'
     AND COALESCE(v_app.request_kind,'INITIAL') <> 'POST_LICENSE' THEN
    BEGIN
      v_prov := public.provision_application_entity(v_app.id);
      IF COALESCE((v_prov->>'success')::boolean, false) THEN
        PERFORM public.licensing_provisioning_enqueue(v_app.id);
        IF NOT COALESCE((v_prov->>'idempotent')::boolean, false) THEN
          INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
          VALUES (v_uid, 'entity_created_after_payment_verification', 'application', v_app.id::text,
                  jsonb_build_object('license_id', v_prov->>'license_id', 'license_number', v_prov->>'license_number',
                                     'licensee_id', v_prov->>'licensee_id', 'payment_id', p.id));
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      v_prov := jsonb_build_object('success', false, 'code', 'PROVISION_FAILED', 'detail', SQLERRM);
      INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
      VALUES (v_uid, 'entity_creation_failed_after_payment_verification', 'application', v_app.id::text,
              jsonb_build_object('detail', SQLERRM, 'payment_id', p.id, 'retry', 'Verify Payment may be repeated safely'));
    END;
  END IF;

  RETURN jsonb_build_object('ok', true, 'payment_id', p.id, 'status', p.status, 'finance_status', p.finance_status,
    'verification_status', p.verification_status, 'decided_at', p.finance_decided_at,
    'invoice', v_invoice, 'provision', v_prov,
    'application_status', v_app.status);
END $function$;

DROP POLICY IF EXISTS staff_responsibility_read ON public.payments;
CREATE POLICY staff_responsibility_read ON public.payments AS RESTRICTIVE FOR SELECT TO authenticated USING (public.application_finance_within_responsibility((SELECT auth.uid()),application_id));

DROP POLICY IF EXISTS staff_responsibility_read ON public.fee_assessments;
CREATE POLICY staff_responsibility_read ON public.fee_assessments AS RESTRICTIVE FOR SELECT TO authenticated USING (public.application_finance_within_responsibility((SELECT auth.uid()),application_id));

DROP POLICY IF EXISTS staff_responsibility_read ON public.fee_components;
CREATE POLICY staff_responsibility_read ON public.fee_components AS RESTRICTIVE FOR SELECT TO authenticated USING (public.application_finance_within_responsibility((SELECT auth.uid()),application_id));

DROP POLICY IF EXISTS staff_responsibility_read ON public.fee_ledger_entries;
CREATE POLICY staff_responsibility_read ON public.fee_ledger_entries AS RESTRICTIVE FOR SELECT TO authenticated USING (public.application_finance_within_responsibility((SELECT auth.uid()),application_id));

DROP POLICY IF EXISTS staff_responsibility_read ON public.application_fp_links;
CREATE POLICY staff_responsibility_read ON public.application_fp_links AS RESTRICTIVE FOR SELECT TO authenticated USING (public.application_fp_within_responsibility((SELECT auth.uid()),application_id));

DROP POLICY IF EXISTS staff_responsibility_read ON public.post_license_fp_subject_links;
CREATE POLICY staff_responsibility_read ON public.post_license_fp_subject_links AS RESTRICTIVE FOR SELECT TO authenticated USING (public.application_fp_within_responsibility((SELECT auth.uid()),application_id));

CREATE POLICY staff_responsibility_read ON public.post_license_effects AS RESTRICTIVE FOR SELECT TO authenticated USING (application_id IS NULL OR public.application_link_within_responsibility((SELECT auth.uid()),application_id));

CREATE POLICY staff_responsibility_read ON public.post_license_acknowledgements AS RESTRICTIVE FOR SELECT TO authenticated USING (application_id IS NULL OR public.application_link_within_responsibility((SELECT auth.uid()),application_id));

CREATE POLICY staff_responsibility_read ON public.twinpeaks_clearances AS RESTRICTIVE FOR SELECT TO authenticated USING (application_id IS NULL OR public.application_link_within_responsibility((SELECT auth.uid()),application_id));

CREATE POLICY staff_responsibility_read ON public.twinpeaks_disagreements AS RESTRICTIVE FOR SELECT TO authenticated USING (application_id IS NULL OR public.application_link_within_responsibility((SELECT auth.uid()),application_id));

CREATE POLICY staff_responsibility_read ON public.application_requirement_migration_status AS RESTRICTIVE FOR SELECT TO authenticated USING (application_id IS NULL OR public.application_link_within_responsibility((SELECT auth.uid()),application_id));

CREATE POLICY staff_responsibility_read ON public.registration_licensing_handoffs AS RESTRICTIVE FOR SELECT TO authenticated USING (application_id IS NULL OR public.application_link_within_responsibility((SELECT auth.uid()),application_id));

CREATE POLICY staff_responsibility_read ON public.fee_assessment_lines AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.is_internal_staff((SELECT auth.uid()))) OR EXISTS(SELECT 1 FROM public.fee_assessments fa WHERE fa.id=assessment_id));
CREATE POLICY staff_responsibility_read ON public.fee_payment_allocations AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.is_internal_staff((SELECT auth.uid()))) OR assessment_id IS NULL OR EXISTS(SELECT 1 FROM public.fee_assessments fa WHERE fa.id=assessment_id));
CREATE POLICY staff_responsibility_read ON public.sufficiency_evaluation_results AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.is_internal_staff((SELECT auth.uid()))) OR EXISTS(SELECT 1 FROM public.sufficiency_evaluations e WHERE e.id=evaluation_id));
CREATE POLICY staff_responsibility_read ON public.sufficiency_overrides AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.is_internal_staff((SELECT auth.uid()))) OR EXISTS(SELECT 1 FROM public.sufficiency_evaluation_results r WHERE r.id=evaluation_result_id));
-- Appeals against a decision: another regulator's appeals stay closed; the appellant and appointed panel members are unaffected.
CREATE POLICY staff_responsibility_read ON public.license_appeals AS RESTRICTIVE FOR SELECT TO authenticated USING (application_id IS NULL OR filed_by=(SELECT auth.uid()) OR public.is_appeal_panel_member((SELECT auth.uid()),id) OR public.application_link_within_responsibility((SELECT auth.uid()),application_id));

-- Stored files: correspondence attachments and payment proofs follow the thread or payment they belong to.
CREATE OR REPLACE FUNCTION public.payment_document_readable(_name text) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT auth.uid() IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.payment_attachments x JOIN public.payments p ON p.id=x.payment_id
   WHERE x.file_path=_name AND NOT public.application_finance_within_responsibility(auth.uid(),p.application_id)) $f$;
REVOKE ALL ON FUNCTION public.payment_document_readable(text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.payment_document_readable(text) TO authenticated,service_role;
CREATE POLICY staff_responsibility_payment_documents ON storage.objects AS RESTRICTIVE FOR SELECT TO authenticated USING (bucket_id<>'payment-documents' OR public.payment_document_readable(name));
CREATE POLICY staff_responsibility_correspondence ON storage.objects AS RESTRICTIVE FOR SELECT TO authenticated USING (bucket_id<>'correspondence' OR public.safe_uuid((storage.foldername(name))[1]) IS NULL OR NOT public.is_internal_staff((SELECT auth.uid())) OR public.correspondence_thread_visible(public.safe_uuid((storage.foldername(name))[1]),(SELECT auth.uid())));
