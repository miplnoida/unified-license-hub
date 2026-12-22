-- Modules 12-13 final closure (2026-12-22)

-- 1. Off-site review: published prudential rating and filed returns for officers who may read the examination.
CREATE OR REPLACE FUNCTION public.examination_review_information(_examination_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE _uid uuid := auth.uid(); _e public.examinations;
BEGIN
  IF _uid IS NULL THEN RAISE EXCEPTION 'not_authorized: sign in to read this examination' USING ERRCODE='42501'; END IF;
  SELECT * INTO _e FROM public.examinations WHERE id = _examination_id;
  IF _e.id IS NULL OR NOT (
       public.is_super_admin(_uid)
       OR (public.is_internal_staff(_uid) AND NOT public.has_external_role(_uid)
           AND public.can_read_examination_in_domain(_uid, _e.entity_id, _e.domain_code))) THEN
    RAISE EXCEPTION 'not_authorized: this examination is not available to you' USING ERRCODE='42501';
  END IF;
  IF NOT public.examination_is_prudential(_examination_id) THEN
    RETURN jsonb_build_object('applies', false, 'rating', NULL, 'returns', '[]'::jsonb);
  END IF;
  RETURN jsonb_build_object(
    'applies', true,
    'rating', (SELECT jsonb_build_object('overall_rating', r.overall_rating, 'approved_at', r.approved_at,
                                         'period_start', r.period_start, 'period_end', r.period_end)
                 FROM public.prudential_risk_of_record r
                WHERE r.entity_id = _e.entity_id AND r.is_current
                ORDER BY r.version_number DESC LIMIT 1),
    'returns', COALESCE((
      SELECT jsonb_agg(s.x ORDER BY s.pe DESC NULLS LAST, s.id)
        FROM (SELECT f.id, p.period_end AS pe,
                     jsonb_build_object('id', f.id, 'filing_reference', f.filing_reference, 'status', f.status,
                                        'return_name', d.name, 'period_label', p.period_label,
                                        'period_end', p.period_end, 'submitted_at', f.submitted_at,
                                        'accepted_at', f.accepted_at) AS x
                FROM public.return_filings f
                LEFT JOIN public.reporting_periods p ON p.id = f.reporting_period_id
                LEFT JOIN public.return_definitions d ON d.id = f.return_definition_id
               WHERE f.entity_id = _e.entity_id AND f.submitted_at IS NOT NULL
               ORDER BY p.period_end DESC NULLS LAST, f.id
               LIMIT 24) s), '[]'::jsonb));
END $$;
REVOKE ALL ON FUNCTION public.examination_review_information(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.examination_review_information(uuid) TO authenticated, service_role;

-- 2. Open corrective actions on an examination: a number only, also for findings the viewer may not open.
CREATE OR REPLACE FUNCTION public.examination_open_corrective_action_count(_examination_id uuid)
RETURNS integer LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT CASE WHEN auth.uid() IS NOT NULL AND EXISTS (
           SELECT 1 FROM public.examinations e
            WHERE e.id = _examination_id
              AND (public.is_super_admin(auth.uid())
                   OR (public.is_internal_staff(auth.uid()) AND NOT public.has_external_role(auth.uid())
                       AND public.can_read_examination_in_domain(auth.uid(), e.entity_id, e.domain_code))))
         THEN (SELECT count(*)::int
                 FROM public.supervisory_remediation_action a
                 JOIN public.supervisory_finding f ON f.id = a.finding_id
                WHERE f.examination_id = _examination_id
                  AND a.status NOT IN ('CLOSED','EFFECTIVE'))
         ELSE NULL END;
$$;
REVOKE ALL ON FUNCTION public.examination_open_corrective_action_count(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.examination_open_corrective_action_count(uuid) TO authenticated, service_role;

-- 3. Thematic reviews: reading and every operation limited to the officer's regulator scope.
CREATE OR REPLACE FUNCTION public.thematic_review_in_scope(_uid uuid, _review_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT _uid IS NOT NULL AND (
    public.is_super_admin(_uid)
    OR COALESCE((
      SELECT NOT public.has_external_role(_uid) AND (
        CASE WHEN tr.regulator_id IS NULL
                  AND NOT EXISTS (SELECT 1 FROM public.thematic_review_entities e WHERE e.review_id = tr.id)
             THEN COALESCE(_uid = tr.created_by, false) OR COALESCE(_uid = tr.lead_officer_id, false)
                  OR COALESCE(_uid = tr.closure_approver_id, false)
             ELSE (tr.regulator_id IS NULL OR public.sec_actor_covers_regulators(_uid, ARRAY[tr.regulator_id]))
                  AND NOT EXISTS (
                    SELECT 1 FROM public.thematic_review_entities e
                     WHERE e.review_id = tr.id
                       AND NOT public.sec_actor_covers_regulators(_uid, public.sec_entity_regulators(e.licensee_id)))
        END)
      FROM public.thematic_reviews tr WHERE tr.id = _review_id), false));
$$;
REVOKE ALL ON FUNCTION public.thematic_review_in_scope(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.thematic_review_in_scope(uuid, uuid) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.can_manage_thematic_review(_review_id uuid DEFAULT NULL::uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT public.is_trusted_service_request()
      OR public.is_super_admin(auth.uid())
      OR (
        NOT public.has_external_role(auth.uid())
        AND public.has_permission(auth.uid(), 'market_conduct', 'initiate_thematic_review')
        AND (_review_id IS NULL OR public.thematic_review_in_scope(auth.uid(), _review_id))
      )
$$;

CREATE OR REPLACE FUNCTION public.thematic_review_scope_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE _uid uuid := auth.uid(); _j jsonb; _rid uuid;
BEGIN
  IF _uid IS NULL OR public.is_trusted_service_request() OR public.is_super_admin(_uid) THEN
    RETURN COALESCE(NEW, OLD);
  END IF;
  IF TG_OP = 'DELETE' THEN _j := to_jsonb(OLD); ELSE _j := to_jsonb(NEW); END IF;
  _rid := CASE WHEN TG_TABLE_NAME = 'thematic_reviews' THEN (_j->>'id')::uuid ELSE (_j->>'review_id')::uuid END;
  IF NOT EXISTS (SELECT 1 FROM public.thematic_reviews WHERE id = _rid) THEN
    RETURN COALESCE(NEW, OLD);
  END IF;
  IF NOT public.thematic_review_in_scope(_uid, _rid) THEN
    RAISE EXCEPTION 'out_of_scope: this thematic review is outside your regulator scope' USING ERRCODE='42501';
  END IF;
  IF TG_TABLE_NAME = 'thematic_review_entities' AND TG_OP <> 'DELETE'
     AND NOT public.sec_actor_covers_regulators(_uid, public.sec_entity_regulators((_j->>'licensee_id')::uuid)) THEN
    RAISE EXCEPTION 'out_of_scope: this institution is outside your regulator scope and cannot be added to the review' USING ERRCODE='42501';
  END IF;
  RETURN COALESCE(NEW, OLD);
END $$;

DROP TRIGGER IF EXISTS trg_thematic_scope_guard ON public.thematic_reviews;
CREATE TRIGGER trg_thematic_scope_guard BEFORE UPDATE OR DELETE ON public.thematic_reviews
  FOR EACH ROW EXECUTE FUNCTION public.thematic_review_scope_guard();
DROP POLICY IF EXISTS thematic_scope_read ON public.thematic_reviews;
CREATE POLICY thematic_scope_read ON public.thematic_reviews AS RESTRICTIVE FOR SELECT TO authenticated
  USING (public.thematic_review_in_scope(auth.uid(), id));

DROP TRIGGER IF EXISTS trg_thematic_scope_guard ON public.thematic_review_actions;
CREATE TRIGGER trg_thematic_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.thematic_review_actions FOR EACH ROW EXECUTE FUNCTION public.thematic_review_scope_guard();
DROP POLICY IF EXISTS thematic_scope_read ON public.thematic_review_actions;
CREATE POLICY thematic_scope_read ON public.thematic_review_actions AS RESTRICTIVE FOR SELECT TO authenticated USING (public.thematic_review_in_scope(auth.uid(), review_id));

DROP TRIGGER IF EXISTS trg_thematic_scope_guard ON public.thematic_review_entities;
CREATE TRIGGER trg_thematic_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.thematic_review_entities FOR EACH ROW EXECUTE FUNCTION public.thematic_review_scope_guard();
DROP POLICY IF EXISTS thematic_scope_read ON public.thematic_review_entities;
CREATE POLICY thematic_scope_read ON public.thematic_review_entities AS RESTRICTIVE FOR SELECT TO authenticated USING (public.thematic_review_in_scope(auth.uid(), review_id));

DROP TRIGGER IF EXISTS trg_thematic_scope_guard ON public.thematic_review_evidence;
CREATE TRIGGER trg_thematic_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.thematic_review_evidence FOR EACH ROW EXECUTE FUNCTION public.thematic_review_scope_guard();
DROP POLICY IF EXISTS thematic_scope_read ON public.thematic_review_evidence;
CREATE POLICY thematic_scope_read ON public.thematic_review_evidence AS RESTRICTIVE FOR SELECT TO authenticated USING (public.thematic_review_in_scope(auth.uid(), review_id));

DROP TRIGGER IF EXISTS trg_thematic_scope_guard ON public.thematic_review_findings;
CREATE TRIGGER trg_thematic_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.thematic_review_findings FOR EACH ROW EXECUTE FUNCTION public.thematic_review_scope_guard();
DROP POLICY IF EXISTS thematic_scope_read ON public.thematic_review_findings;
CREATE POLICY thematic_scope_read ON public.thematic_review_findings AS RESTRICTIVE FOR SELECT TO authenticated USING (public.thematic_review_in_scope(auth.uid(), review_id));

DROP TRIGGER IF EXISTS trg_thematic_scope_guard ON public.thematic_review_letters;
CREATE TRIGGER trg_thematic_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.thematic_review_letters FOR EACH ROW EXECUTE FUNCTION public.thematic_review_scope_guard();
DROP POLICY IF EXISTS thematic_scope_read ON public.thematic_review_letters;
CREATE POLICY thematic_scope_read ON public.thematic_review_letters AS RESTRICTIVE FOR SELECT TO authenticated USING (public.thematic_review_in_scope(auth.uid(), review_id));

DROP TRIGGER IF EXISTS trg_thematic_scope_guard ON public.thematic_review_products;
CREATE TRIGGER trg_thematic_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.thematic_review_products FOR EACH ROW EXECUTE FUNCTION public.thematic_review_scope_guard();
DROP POLICY IF EXISTS thematic_scope_read ON public.thematic_review_products;
CREATE POLICY thematic_scope_read ON public.thematic_review_products AS RESTRICTIVE FOR SELECT TO authenticated USING (public.thematic_review_in_scope(auth.uid(), review_id));

DROP TRIGGER IF EXISTS trg_thematic_scope_guard ON public.thematic_review_reports;
CREATE TRIGGER trg_thematic_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.thematic_review_reports FOR EACH ROW EXECUTE FUNCTION public.thematic_review_scope_guard();
DROP POLICY IF EXISTS thematic_scope_read ON public.thematic_review_reports;
CREATE POLICY thematic_scope_read ON public.thematic_review_reports AS RESTRICTIVE FOR SELECT TO authenticated USING (public.thematic_review_in_scope(auth.uid(), review_id));

DROP TRIGGER IF EXISTS trg_thematic_scope_guard ON public.thematic_review_status_history;
CREATE TRIGGER trg_thematic_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.thematic_review_status_history FOR EACH ROW EXECUTE FUNCTION public.thematic_review_scope_guard();
DROP POLICY IF EXISTS thematic_scope_read ON public.thematic_review_status_history;
CREATE POLICY thematic_scope_read ON public.thematic_review_status_history AS RESTRICTIVE FOR SELECT TO authenticated USING (public.thematic_review_in_scope(auth.uid(), review_id));