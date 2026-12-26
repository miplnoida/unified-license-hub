-- Explicit forward corrections after the saved structure snapshot.
-- Production uses the strict password boundary with matching service code.
-- 0434 is development-only compatibility staging and is intentionally NOT installed.
-- Release correction from 0428_password_change_required_server_side.sql
-- A required password change is enforced by the server, not only by the browser.
--
-- The application shell redirects an account that must change its password, but the
-- application list function answered regardless, so the rule could be stepped around by
-- calling the function directly. The function now refuses until the new password is saved.
--
-- Applies to: public.get_application_list_page

SET search_path = '';

CREATE OR REPLACE FUNCTION public.get_application_list_page(_page integer, _page_size integer, _search text, _search_mode text, _status text, _version_id uuid, _sort_by text, _sort_dir text, _licensee_id uuid DEFAULT NULL::uuid, _sector_id uuid DEFAULT NULL::uuid, _sla text DEFAULT NULL::text, _status_group text DEFAULT NULL::text)
 RETURNS TABLE(id uuid, application_number text, applicant_id uuid, applicant_name text, applicant_email text, license_type text, status text, data jsonb, submitted_at timestamp with time zone, created_at timestamp with time zone, form_version_id uuid, sector_id uuid, resolved_sector_id uuid, sub_sector_id uuid, category_id uuid, service_id uuid, sector_name text, sub_sector_name text, category_name text, service_name text, payment_id uuid, payment_amount numeric, payment_status text, payment_currency text, payment_method text, payment_paid_at timestamp with time zone, action_count integer, total_count bigint)
 LANGUAGE plpgsql
 STABLE
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_is_internal boolean;
  v_page_size int := GREATEST(1, LEAST(_page_size, 200));
  v_offset int := GREATEST(0, _page) * v_page_size;
  v_search text := NULLIF(trim(coalesce(_search, '')), '');
  v_mode text := lower(coalesce(_search_mode, 'contains'));
  v_status text := NULLIF(_status, 'all');
  v_sla text := NULLIF(lower(coalesce(_sla, '')), '');
  v_status_group text := NULLIF(lower(coalesce(_status_group, '')), '');
  v_sort text := lower(coalesce(_sort_by, 'created_at'));
  v_dir text := lower(coalesce(_sort_dir, 'desc'));
  v_self_licensee_id uuid;
  v_submitted_set text[] := ARRAY['submitted','in_progress'];
  v_returned_set text[] := ARRAY['resubmission_requested','query_raised'];
  v_sla_cutoff timestamptz := now() - interval '30 days';
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'UNAUTHORIZED' USING ERRCODE = 'insufficient_privilege';
  END IF;

  -- A required password change is enforced here as well, not only in the browser:
  -- until the new password is saved, this account reads no application records.
  IF EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = v_uid AND p.force_password_change) THEN
    RAISE EXCEPTION 'PASSWORD_CHANGE_REQUIRED' USING ERRCODE = 'insufficient_privilege';
  END IF;

  v_is_internal := public.has_role(v_uid, 'super_admin'::app_role)
                OR public.has_role(v_uid, 'admin'::app_role)
                OR public.has_role(v_uid, 'supervisor'::app_role)
                OR public.has_role(v_uid, 'licensing_officer'::app_role)
                OR public.has_role(v_uid, 'analyst'::app_role);

  SELECT p.licensee_id
  INTO v_self_licensee_id
  FROM public.profiles p
  WHERE p.id = v_uid;

  IF v_sort NOT IN ('created_at', 'submitted_at', 'application_number') THEN v_sort := 'created_at'; END IF;
  IF v_dir NOT IN ('asc', 'desc') THEN v_dir := 'desc'; END IF;
  IF v_mode NOT IN ('contains', 'starts_with', 'exact') THEN v_mode := 'contains'; END IF;

  RETURN QUERY
  WITH access_scope AS (
    SELECT DISTINCT target_licensee_id
    FROM (
      SELECT CASE
        WHEN v_is_internal THEN NULL::uuid
        WHEN _licensee_id IS NOT NULL AND EXISTS (
          SELECT 1
          FROM public.ppoc_entity_mappings pem
          WHERE pem.ppoc_user_id = v_uid
            AND pem.licensee_id = _licensee_id
            AND pem.is_active = true
        ) THEN _licensee_id
        WHEN _licensee_id IS NOT NULL AND v_self_licensee_id = _licensee_id THEN _licensee_id
        WHEN _licensee_id IS NULL AND v_self_licensee_id IS NOT NULL THEN v_self_licensee_id
        WHEN _licensee_id IS NULL THEN NULL::uuid
        ELSE NULL::uuid
      END AS target_licensee_id
    ) s
    WHERE target_licensee_id IS NOT NULL
  ),
  linked_applications AS (
    SELECT DISTINCT a.id AS application_id
    FROM public.applications a
    WHERE a.applicant_id = v_uid

    UNION

    SELECT DISTINCT lic.application_id AS application_id
    FROM access_scope sc
    JOIN public.licensees l ON l.id = sc.target_licensee_id
    JOIN public.licenses lic ON lic.id = l.license_id
    WHERE lic.application_id IS NOT NULL

    UNION

    SELECT DISTINCT a.id AS application_id
    FROM access_scope sc
    JOIN public.applications a
      ON NULLIF(a.data->>'licensee_id', '')::uuid = sc.target_licensee_id

    UNION

    SELECT DISTINCT a.id AS application_id
    FROM access_scope sc
    JOIN public.licensees l ON l.id = sc.target_licensee_id
    JOIN public.profiles p ON p.licensee_id = l.id
    JOIN public.applications a ON a.applicant_id = p.id
  ),
  enriched AS (
    SELECT
      a.*,
      lic.id AS linked_license_id,
      lic.sector_id AS linked_license_sector_id,
      lic.sub_sector_id AS linked_license_sub_sector_id,
      lic.category_id AS linked_license_category_id,
      l.id AS linked_licensee_id,
      l.sector_id AS linked_licensee_sector_id,
      l.sub_sector_id AS linked_licensee_sub_sector_id,
      l.category_id AS linked_licensee_category_id,
      COALESCE(
        NULLIF(a.data->>'sector_id', '')::uuid,
        lic.sector_id,
        l.sector_id
      ) AS resolved_sector_id_value,
      COALESCE(NULLIF(a.data->>'sub_sector_id', '')::uuid, lic.sub_sector_id, l.sub_sector_id) AS resolved_sub_sector_id_value,
      COALESCE(NULLIF(a.data->>'category_id', '')::uuid, lic.category_id, l.category_id) AS resolved_category_id_value,
      NULLIF(a.data->>'service_id', '')::uuid AS resolved_service_id_value
    FROM public.applications a
    LEFT JOIN public.licenses lic ON lic.application_id = a.id
    LEFT JOIN public.licensees l ON l.id = public.entity_for_license(lic.id)
    WHERE
      (
        v_is_internal
        OR a.id IN (SELECT la.application_id FROM linked_applications la)
      )
      AND (
        NOT v_is_internal
        OR (
          a.status <> 'draft'
          AND NOT (
            a.status = 'in_progress'
            AND a.submitted_at IS NULL
            AND a.workflow_id IS NULL
            AND a.current_step_id IS NULL
          )
        )
      )
      AND (
        v_status IS NULL
        OR (v_status = 'resubmission_requested' AND a.status IN ('resubmission_requested', 'query_raised'))
        OR a.status = v_status
      )
      AND (
        v_status_group IS NULL
        OR (v_status_group = 'pending' AND a.status = ANY(v_submitted_set))
        OR (v_status_group = 'returned' AND a.status = ANY(v_returned_set))
        OR (v_status_group = 'approved' AND a.status = 'approved')
        OR (v_status_group = 'rejected' AND a.status = 'rejected')
      )
      AND (
        v_sla IS NULL
        OR (v_sla = 'pending' AND a.status = ANY(v_submitted_set))
        OR (v_sla = 'breached' AND a.status = ANY(v_submitted_set) AND a.submitted_at IS NOT NULL AND a.submitted_at < v_sla_cutoff)
        OR (v_sla = 'due_soon' AND a.status = ANY(v_submitted_set) AND a.submitted_at IS NOT NULL AND a.submitted_at < (now() - interval '20 days') AND a.submitted_at >= v_sla_cutoff)
      )
      AND (
        _version_id IS NULL
        OR a.form_version_id = _version_id
        OR (
          a.data ? 'form_version_ids'
          AND EXISTS (
            SELECT 1
            FROM jsonb_each_text(a.data->'form_version_ids') v(k, val)
            WHERE val::uuid = _version_id
          )
        )
      )
      AND (
        _sector_id IS NULL
        OR COALESCE(NULLIF(a.data->>'sector_id', '')::uuid, lic.sector_id, l.sector_id) = _sector_id
      )
      AND (
        v_search IS NULL
        OR (
          CASE v_mode
            WHEN 'exact' THEN lower(a.application_number) = lower(v_search)
            WHEN 'starts_with' THEN lower(a.application_number) LIKE lower(v_search) || '%'
            ELSE lower(a.application_number) LIKE '%' || lower(v_search) || '%'
          END
        )
        OR EXISTS (
          SELECT 1
          FROM public.profiles p
          WHERE p.id = a.applicant_id
            AND (
              CASE v_mode
                WHEN 'exact' THEN lower(coalesce(p.full_name, '')) = lower(v_search) OR lower(coalesce(p.email, '')) = lower(v_search)
                WHEN 'starts_with' THEN lower(coalesce(p.full_name, '')) LIKE lower(v_search) || '%' OR lower(coalesce(p.email, '')) LIKE lower(v_search) || '%'
                ELSE lower(coalesce(p.full_name, '')) LIKE '%' || lower(v_search) || '%' OR lower(coalesce(p.email, '')) LIKE '%' || lower(v_search) || '%'
              END
            )
        )
        OR EXISTS (
          SELECT 1
          FROM public.pre_license_users pl
          WHERE pl.id = a.applicant_id
            AND (
              CASE v_mode
                WHEN 'exact' THEN lower(coalesce(pl.full_name, '')) = lower(v_search) OR lower(coalesce(pl.email, '')) = lower(v_search)
                WHEN 'starts_with' THEN lower(coalesce(pl.full_name, '')) LIKE lower(v_search) || '%' OR lower(coalesce(pl.email, '')) LIKE lower(v_search) || '%'
                ELSE lower(coalesce(pl.full_name, '')) LIKE '%' || lower(v_search) || '%' OR lower(coalesce(pl.email, '')) LIKE '%' || lower(v_search) || '%'
              END
            )
        )
      )
  ),
  counted AS (
    SELECT count(*) AS total FROM enriched
  ),
  ordered AS (
    SELECT e.*
    FROM enriched e
    ORDER BY
      CASE WHEN v_sort = 'application_number' AND v_dir = 'asc' THEN e.application_number END ASC,
      CASE WHEN v_sort = 'application_number' AND v_dir = 'desc' THEN e.application_number END DESC,
      CASE WHEN v_sort = 'submitted_at' AND v_dir = 'asc' THEN e.submitted_at END ASC NULLS LAST,
      CASE WHEN v_sort = 'submitted_at' AND v_dir = 'desc' THEN e.submitted_at END DESC NULLS LAST,
      CASE WHEN v_sort = 'created_at' AND v_dir = 'asc' THEN e.created_at END ASC,
      CASE WHEN v_sort = 'created_at' AND v_dir = 'desc' THEN e.created_at END DESC,
      e.created_at DESC
    LIMIT v_page_size OFFSET v_offset
  )
  SELECT
    o.id,
    o.application_number,
    o.applicant_id,
    coalesce(p.full_name, pl.full_name, '')::text AS applicant_name,
    coalesce(p.email, pl.email, '')::text AS applicant_email,
    o.license_type,
    o.status::text,
    o.data,
    o.submitted_at,
    o.created_at,
    o.form_version_id,
    NULLIF(o.data->>'sector_id', '')::uuid AS sector_id,
    o.resolved_sector_id_value AS resolved_sector_id,
    NULLIF(o.data->>'sub_sector_id', '')::uuid AS sub_sector_id,
    NULLIF(o.data->>'category_id', '')::uuid AS category_id,
    NULLIF(o.data->>'service_id', '')::uuid AS service_id,
    sec.name::text AS sector_name,
    sub.name::text AS sub_sector_name,
    cat.name::text AS category_name,
    svc.name::text AS service_name,
    pay.id AS payment_id,
    pay.amount AS payment_amount,
    pay.status::text AS payment_status,
    pay.currency AS payment_currency,
    pay.payment_method::text AS payment_method,
    pay.paid_at AS payment_paid_at,
    coalesce(act.cnt, 0)::int AS action_count,
    (SELECT total FROM counted) AS total_count
  FROM ordered o
  LEFT JOIN public.profiles p ON p.id = o.applicant_id
  LEFT JOIN public.pre_license_users pl ON pl.id = o.applicant_id
  LEFT JOIN public.sectors sec ON sec.id = o.resolved_sector_id_value
  LEFT JOIN public.sub_sectors sub ON sub.id = o.resolved_sub_sector_id_value
  LEFT JOIN public.categories cat ON cat.id = o.resolved_category_id_value
  LEFT JOIN public.services svc ON svc.id = o.resolved_service_id_value
  LEFT JOIN LATERAL (
    SELECT pp.id, pp.amount, pp.status, pp.currency, pp.payment_method, pp.paid_at
    FROM public.payments pp
    WHERE pp.application_id = o.id
    ORDER BY
      CASE
        WHEN lower(pp.status::text) IN ('completed', 'success', 'paid') THEN 1
        WHEN lower(pp.status::text) IN ('pending', 'processing', 'initiated') THEN 2
        ELSE 3
      END,
      pp.created_at DESC
    LIMIT 1
  ) pay ON TRUE
  LEFT JOIN LATERAL (
    SELECT count(*)::int AS cnt
    FROM public.approval_actions aa
    WHERE aa.application_id = o.id
  ) act ON TRUE;
END;
$function$



-- Release correction from 0429_review_comments_staff_only.sql
-- Internal review comments are read only by the staff who hold the review permission
-- for the record's current workflow step.
--
-- The read rule pointed at the general "can this person see this record" test, which
-- also answers yes for the person who filed the record. A complainant could therefore
-- read the officers' internal comments on their own complaint. The comments now have
-- their own test that leaves that branch out.

SET search_path = '';

CREATE OR REPLACE FUNCTION public.can_read_review_comments(_user_id uuid, _entity_type text, _entity_id uuid)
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

  IF EXISTS (SELECT 1 FROM public.profiles ps WHERE ps.id = _user_id AND ps.status = 'inactive') THEN
    RETURN false;
  END IF;

  IF public.is_collab_admin(_user_id) THEN
    RETURN true;
  END IF;

  -- The person who filed the record is not an officer: internal review comments stay
  -- with the staff who hold the review permission for the record's current step.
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

REVOKE EXECUTE ON FUNCTION public.can_read_review_comments(uuid, text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.can_read_review_comments(uuid, text, uuid) TO authenticated, service_role;

DROP POLICY IF EXISTS review_comments_select ON public.review_comments;

CREATE POLICY review_comments_select ON public.review_comments
  FOR SELECT TO authenticated
  USING (public.can_read_review_comments((SELECT auth.uid()), entity_type, entity_id));


-- Release correction from 0430_jurisdiction_decision_needs_decide_permission.sql
-- A jurisdiction decision is recorded only by the decision command, which requires the
-- decide jurisdiction permission.

-- The table's write rule accepted anyone with the complaint edit permission, so an officer
-- could set a decided outcome directly and step around the decision command and its checks.
-- A trigger now refuses a direct write that carries a decision unless the caller holds the
-- decide jurisdiction permission. The decision command itself already requires it, so it
-- keeps working unchanged.

SET search_path = '';

CREATE OR REPLACE FUNCTION public.complaint_jurisdiction_decision_guard()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  -- Server routines and service-role callers carry no browser session; they are the
  -- trusted path and are left alone.
  IF v_uid IS NULL THEN
    RETURN NEW;
  END IF;

  IF public.is_super_admin(v_uid) THEN
    RETURN NEW;
  END IF;

  IF (TG_OP = 'INSERT' AND (NEW.status = 'DECIDED' OR NEW.decision_outcome IS NOT NULL))
     OR (TG_OP = 'UPDATE' AND (
           NEW.status IS DISTINCT FROM OLD.status
        OR NEW.decision_outcome IS DISTINCT FROM OLD.decision_outcome
        OR NEW.decision_date IS DISTINCT FROM OLD.decision_date
        OR NEW.decision_by IS DISTINCT FROM OLD.decision_by
        OR NEW.legal_basis IS DISTINCT FROM OLD.legal_basis
        OR NEW.policy_basis IS DISTINCT FROM OLD.policy_basis
        OR NEW.partial_scope_summary IS DISTINCT FROM OLD.partial_scope_summary
        OR NEW.outside_scope_summary IS DISTINCT FROM OLD.outside_scope_summary
        OR NEW.referred_to IS DISTINCT FROM OLD.referred_to
        OR NEW.reopened_at IS DISTINCT FROM OLD.reopened_at
        OR NEW.reopened_by IS DISTINCT FROM OLD.reopened_by
        OR NEW.reopen_reason IS DISTINCT FROM OLD.reopen_reason
     )) THEN
    IF NOT public.has_complaint_perm(v_uid, 'decide_jurisdiction') THEN
      RAISE EXCEPTION 'A jurisdiction decision requires the decide jurisdiction permission'
        USING ERRCODE = '42501';
    END IF;
  END IF;

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_complaint_jurisdiction_decision_guard
  ON public.complaint_jurisdiction_assessments;

CREATE TRIGGER trg_complaint_jurisdiction_decision_guard
  BEFORE INSERT OR UPDATE ON public.complaint_jurisdiction_assessments
  FOR EACH ROW EXECUTE FUNCTION public.complaint_jurisdiction_decision_guard();


-- Release correction from 0431_review_suggestions_staff_only.sql
-- Review suggestions follow the same read rule as internal review comments: only the staff
-- who hold the review permission for the record's current workflow step.

-- The suggestions table reused the general "can this person see this record" test, which also
-- answers yes for the person who filed the record. It now uses the same dedicated test the
-- review comments were given.

SET search_path = '';

DROP POLICY IF EXISTS review_suggestions_select ON public.review_suggestions;

CREATE POLICY review_suggestions_select ON public.review_suggestions
  FOR SELECT TO authenticated
  USING (public.can_read_review_comments((SELECT auth.uid()), entity_type, entity_id));


-- Release correction from 0432_forced_password_change_shared_boundary.sql
CREATE OR REPLACE FUNCTION public.password_change_session_allowed() RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$ SELECT CASE WHEN auth.uid() IS NULL THEN false WHEN NOT public.auth_session_admitted() OR public.auth_session_locked() THEN false WHEN NOT (COALESCE((SELECT p.two_factor_enabled FROM public.profiles p WHERE p.id=auth.uid()),false) OR COALESCE((SELECT u.two_factor_enabled FROM public.pre_license_users u WHERE u.id=auth.uid()),false)) THEN true ELSE EXISTS (SELECT 1 FROM public.auth_second_factor_sessions s WHERE s.session_id::text=NULLIF(auth.jwt()->>'session_id','') AND s.user_id=auth.uid() AND s.revoked_at IS NULL AND s.expires_at>now()) END $$;
REVOKE ALL ON FUNCTION public.password_change_session_allowed() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.password_change_session_allowed() TO authenticated,service_role;
CREATE OR REPLACE FUNCTION public.second_factor_satisfied() RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$ SELECT CASE WHEN auth.uid() IS NULL THEN true WHEN COALESCE((SELECT p.force_password_change FROM public.profiles p WHERE p.id=auth.uid()),false) THEN false ELSE public.password_change_session_allowed() END $$;
CREATE OR REPLACE FUNCTION public.second_factor_request_gate() RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$ DECLARE v_path text := COALESCE(current_setting('request.path',true),''); BEGIN PERFORM set_config('response.headers','[{"X-Second-Factor-Gate": "on"}]',true); IF auth.uid() IS NULL THEN RETURN; END IF; IF public.auth_session_locked() THEN RAISE EXCEPTION 'ACCOUNT_LOCKED' USING ERRCODE='42501',HINT='Sign-in for this account is temporarily locked.'; END IF; IF public.second_factor_satisfied() THEN PERFORM public.staff_function_request_gate(v_path); RETURN; END IF; IF v_path IN ('/rpc/second_factor_satisfied','/rpc/second_factor_revoke_current','/rpc/password_change_session_allowed') THEN RETURN; END IF; IF NOT public.auth_session_admitted() THEN RAISE EXCEPTION 'APP_SIGN_IN_REQUIRED' USING ERRCODE='42501',HINT='Sign in on the sign-in page to continue.'; END IF; IF COALESCE((SELECT p.force_password_change FROM public.profiles p WHERE p.id=auth.uid()),false) THEN RAISE EXCEPTION 'PASSWORD_CHANGE_REQUIRED' USING ERRCODE='42501',HINT='Save your new password before opening protected records.'; END IF; RAISE EXCEPTION 'SECOND_FACTOR_REQUIRED' USING ERRCODE='42501',HINT='Complete the sign-in code check for this session.'; END $$;
REVOKE ALL ON FUNCTION public.second_factor_satisfied(),public.second_factor_request_gate() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.second_factor_satisfied() TO authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.second_factor_request_gate() TO authenticated,service_role;

-- Release correction from 0433_record_scoped_return_workflow_view.sql
CREATE OR REPLACE FUNCTION public.return_workflow_view(_return_id uuid) RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public AS $$ DECLARE v_global boolean; v_id uuid; v_name text; v_active boolean; v_count integer:=0; v_reason text; BEGIN PERFORM public.return_filed_require(_return_id); SELECT COALESCE((value->>'return_review_enabled')::boolean,true) INTO v_global FROM public.site_settings WHERE key='review_settings'; v_global:=COALESCE(v_global,true); IF v_global THEN v_id:=public.resolve_return_workflow(_return_id); END IF; IF v_id IS NOT NULL THEN SELECT name,is_active INTO v_name,v_active FROM public.approval_workflows WHERE id=v_id; SELECT count(*) INTO v_count FROM public.approval_steps WHERE workflow_id=v_id; END IF; v_reason:=CASE WHEN NOT v_global THEN 'global_disabled' WHEN v_id IS NULL THEN 'no_matched_workflow' WHEN NOT COALESCE(v_active,false) THEN 'workflow_inactive' WHEN v_count=0 THEN 'no_steps' ELSE 'enabled' END; RETURN jsonb_build_object('enabled',v_reason='enabled','reason',v_reason,'global_review_enabled',v_global,'workflow_id',v_id,'workflow_name',v_name,'step_count',v_count); END $$; REVOKE ALL ON FUNCTION public.return_workflow_view(uuid) FROM PUBLIC,anon; GRANT EXECUTE ON FUNCTION public.return_workflow_view(uuid) TO authenticated,service_role;
REVOKE SELECT ON public.correspondence_threads,public.correspondence_messages,public.correspondence_attachments,public.correspondence_events FROM anon;
DO $$ BEGIN IF has_table_privilege('anon','public.correspondence_threads','SELECT') OR has_table_privilege('anon','public.correspondence_messages','SELECT') OR has_table_privilege('anon','public.correspondence_attachments','SELECT') OR has_table_privilege('anon','public.correspondence_events','SELECT') THEN RAISE EXCEPTION 'Anonymous correspondence read grants remain'; END IF; END $$;