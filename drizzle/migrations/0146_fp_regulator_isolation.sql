
-- Fit & Proper regulator isolation: permission alone never opens another regulator's records.

CREATE OR REPLACE FUNCTION public.fp_is_staff(_user uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT _user IS NOT NULL AND (public.is_internal_staff(_user) OR public.is_fp_staff(_user));
$f$;

-- Authorised regulators come from the staff profile and active portfolios only.
CREATE OR REPLACE FUNCTION public.fp_staff_covers(_user uuid, _regulators uuid[], _any boolean DEFAULT false)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT _user IS NOT NULL AND (
    public.is_super_admin(_user)
    OR (cardinality(COALESCE(_regulators,'{}'::uuid[])) > 0
        AND CASE WHEN _any THEN _regulators && public.sec_user_regulators(_user)
                 ELSE _regulators <@ public.sec_user_regulators(_user) END));
$f$;

CREATE OR REPLACE FUNCTION public.fp_individual_regulators(_individual_id uuid)
RETURNS uuid[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT COALESCE(array_agg(DISTINCT x), '{}'::uuid[]) FROM (
    SELECT fi.regulator_id AS x FROM public.fp_individuals fi WHERE fi.id = _individual_id
    UNION SELECT a.regulator_id FROM public.fp_assessments a WHERE a.individual_id = _individual_id
    UNION SELECT unnest(public.sec_entity_regulators(r.licensee_id))
            FROM public.fp_individual_roles r WHERE r.individual_id = _individual_id AND r.licensee_id IS NOT NULL
    UNION SELECT unnest(public.sec_entity_regulators(a.licensee_id))
            FROM public.fp_assessments a WHERE a.individual_id = _individual_id AND a.licensee_id IS NOT NULL
    UNION SELECT ap.regulator_id FROM public.fp_assessments a
            JOIN public.application_fp_links l ON l.assessment_id = a.id
            JOIN public.applications ap ON ap.id = l.application_id
           WHERE a.individual_id = _individual_id
  ) s WHERE x IS NOT NULL;
$f$;

CREATE OR REPLACE FUNCTION public.fp_assessment_regulators(_assessment_id uuid)
RETURNS uuid[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT COALESCE(
    CASE WHEN a.regulator_id IS NOT NULL THEN ARRAY[a.regulator_id] END,
    NULLIF(public.sec_entity_regulators(a.licensee_id), '{}'::uuid[]),
    (SELECT array_agg(DISTINCT ap.regulator_id) FROM public.application_fp_links l
       JOIN public.applications ap ON ap.id = l.application_id
      WHERE l.assessment_id = a.id AND ap.regulator_id IS NOT NULL),
    public.fp_individual_regulators(a.individual_id))
  FROM public.fp_assessments a WHERE a.id = _assessment_id;
$f$;

-- Staff reach a person when they cover one of the person's regulators; a person with no
-- regulator at all stays with the staff member who registered them (and Super Admin).
CREATE OR REPLACE FUNCTION public.fp_staff_covers_individual(_user uuid, _individual_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT public.is_super_admin(_user)
      OR public.fp_staff_covers(_user, public.fp_individual_regulators(_individual_id), true)
      OR (cardinality(public.fp_individual_regulators(_individual_id)) = 0
          AND EXISTS (SELECT 1 FROM public.fp_individuals fi WHERE fi.id = _individual_id AND fi.created_by = _user));
$f$;

CREATE OR REPLACE FUNCTION public.fp_staff_covers_assessment(_user uuid, _assessment_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT public.is_super_admin(_user)
      OR public.fp_staff_covers(_user, public.fp_assessment_regulators(_assessment_id), false)
      OR (cardinality(COALESCE(public.fp_assessment_regulators(_assessment_id),'{}'::uuid[])) = 0
          AND EXISTS (SELECT 1 FROM public.fp_assessments a WHERE a.id = _assessment_id AND a.created_by = _user));
$f$;

REVOKE ALL ON FUNCTION public.fp_is_staff(uuid), public.fp_staff_covers(uuid, uuid[], boolean),
  public.fp_individual_regulators(uuid), public.fp_assessment_regulators(uuid),
  public.fp_staff_covers_individual(uuid, uuid), public.fp_staff_covers_assessment(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fp_is_staff(uuid), public.fp_staff_covers(uuid, uuid[], boolean),
  public.fp_individual_regulators(uuid), public.fp_assessment_regulators(uuid),
  public.fp_staff_covers_individual(uuid, uuid), public.fp_staff_covers_assessment(uuid, uuid) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.fp_regulator_visible(_row_regulator_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT public.is_super_admin(auth.uid())
      OR (_row_regulator_id IS NOT NULL
          AND _row_regulator_id = ANY(public.sec_user_regulators(auth.uid())));
$f$;

CREATE OR REPLACE FUNCTION public.can_read_fp_individual(_user uuid, _individual_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT public.is_super_admin(_user)
      OR EXISTS (SELECT 1 FROM public.fp_individuals fi WHERE fi.id=_individual_id AND fi.user_id=_user)
      OR ((public.has_permission(_user,'fit_and_proper','view_all_entities')
           OR (public.has_permission(_user,'fit_and_proper','view')
               AND EXISTS (SELECT 1 FROM public.fp_individual_roles r
                            WHERE r.individual_id = _individual_id
                              AND public.user_has_entity_assignment(_user, r.licensee_id,
                                    public.regulatory_function_for_module('fit_and_proper')))))
          AND public.fp_staff_covers_individual(_user, _individual_id));
$f$;

CREATE OR REPLACE FUNCTION public.can_read_fp_assessment(_user uuid, _assessment_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT public.is_super_admin(_user)
      OR EXISTS (SELECT 1 FROM public.fp_assessments a WHERE a.id = _assessment_id AND a.submitted_by = _user)
      OR (EXISTS (SELECT 1 FROM public.fp_assessments a
                   WHERE a.id = _assessment_id
                     AND (a.created_by = _user
                          OR public.has_permission(_user,'fit_and_proper','view_all_entities')
                          OR (public.has_permission(_user,'fit_and_proper','view')
                              AND public.user_has_entity_assignment(_user, a.licensee_id,
                                    public.regulatory_function_for_module('fit_and_proper')))))
          AND (NOT public.fp_is_staff(_user) OR public.fp_staff_covers_assessment(_user, _assessment_id)));
$f$;

CREATE OR REPLACE FUNCTION public.can_read_fp_licensee(_user uuid, _licensee_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT public.is_super_admin(_user)
      OR ((public.has_permission(_user,'fit_and_proper','view_all_entities')
           OR (public.has_permission(_user,'fit_and_proper','view')
               AND (_licensee_id IS NULL
                    OR public.user_has_entity_assignment(_user, _licensee_id,
                         public.regulatory_function_for_module('fit_and_proper')))))
          AND (_licensee_id IS NULL
               OR public.fp_staff_covers(_user, public.sec_entity_regulators(_licensee_id), false)))
      OR (public.has_permission(_user,'fit_and_proper','view')
          AND EXISTS (SELECT 1 FROM public.entity_user_access eua
                       WHERE eua.entity_id=_licensee_id AND eua.user_id=_user
                         AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)));
$f$;

-- One write boundary for every Fit & Proper table: staff must cover the record's own regulator.
CREATE OR REPLACE FUNCTION public.fp_scope_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $f$
DECLARE
  uid uuid := auth.uid();
  kind text := TG_ARGV[0];
  j jsonb;
  regs uuid[] := '{}';
  any_mode boolean := false;
  creator uuid;
  v_assessment uuid;
  v_individual uuid;
BEGIN
  IF uid IS NULL OR public.is_super_admin(uid) OR NOT public.fp_is_staff(uid) THEN
    RETURN COALESCE(NEW, OLD);
  END IF;
  j := CASE WHEN TG_OP = 'DELETE' THEN to_jsonb(OLD) ELSE to_jsonb(NEW) END;

  IF kind = 'individual' THEN
    IF TG_OP = 'INSERT' THEN RETURN NEW; END IF;
    regs := public.fp_individual_regulators((j->>'id')::uuid);
    any_mode := true;
    creator := NULLIF(j->>'created_by','')::uuid;
  ELSIF kind = 'role' THEN
    regs := public.sec_entity_regulators(NULLIF(j->>'licensee_id','')::uuid);
    IF cardinality(regs) = 0 THEN
      regs := public.fp_individual_regulators((j->>'individual_id')::uuid);
      any_mode := true;
    END IF;
    creator := (SELECT fi.created_by FROM public.fp_individuals fi WHERE fi.id = (j->>'individual_id')::uuid);
  ELSIF kind = 'assessment' THEN
    IF TG_OP = 'INSERT' THEN
      regs := COALESCE(
        CASE WHEN NULLIF(j->>'regulator_id','') IS NOT NULL THEN ARRAY[(j->>'regulator_id')::uuid] END,
        NULLIF(public.sec_entity_regulators(NULLIF(j->>'licensee_id','')::uuid), '{}'::uuid[]),
        public.fp_individual_regulators((j->>'individual_id')::uuid));
      creator := uid;
    ELSE
      regs := COALESCE(public.fp_assessment_regulators((j->>'id')::uuid), '{}'::uuid[]);
      creator := NULLIF(j->>'created_by','')::uuid;
      IF TG_OP = 'UPDATE' AND NEW.regulator_id IS DISTINCT FROM OLD.regulator_id
         AND NEW.regulator_id IS NOT NULL
         AND NOT public.fp_staff_covers(uid, ARRAY[NEW.regulator_id], false) THEN
        RAISE EXCEPTION 'this record belongs to a regulator outside your authorised scope' USING ERRCODE = '42501';
      END IF;
    END IF;
  ELSIF kind = 'committee' THEN
    regs := CASE WHEN NULLIF(j->>'regulator_id','') IS NOT NULL THEN ARRAY[(j->>'regulator_id')::uuid] ELSE '{}'::uuid[] END;
    IF TG_OP = 'UPDATE' AND OLD.regulator_id IS DISTINCT FROM NEW.regulator_id
       AND NOT public.fp_staff_covers(uid, CASE WHEN OLD.regulator_id IS NULL THEN '{}'::uuid[] ELSE ARRAY[OLD.regulator_id] END, false) THEN
      RAISE EXCEPTION 'this committee belongs to a regulator outside your authorised scope' USING ERRCODE = '42501';
    END IF;
  ELSIF kind = 'committee_member' THEN
    regs := COALESCE((SELECT ARRAY[c.regulator_id] FROM public.fp_committees c
                       WHERE c.id = (j->>'committee_id')::uuid AND c.regulator_id IS NOT NULL), '{}'::uuid[]);
  ELSE
    v_assessment := NULLIF(j->>'assessment_id','')::uuid;
    v_individual := NULLIF(j->>'individual_id','')::uuid;
    IF kind = 'by_determination' AND NULLIF(j->>'determination_id','') IS NOT NULL THEN
      SELECT d.assessment_id, COALESCE(v_individual, d.individual_id) INTO v_assessment, v_individual
        FROM public.fp_determinations d WHERE d.id = (j->>'determination_id')::uuid;
    ELSIF kind = 'task_evidence' THEN
      SELECT t.assessment_id, t.individual_id INTO v_assessment, v_individual
        FROM public.fp_manual_screening_tasks t WHERE t.id = (j->>'task_id')::uuid;
    END IF;
    IF v_assessment IS NOT NULL THEN
      regs := COALESCE(public.fp_assessment_regulators(v_assessment), '{}'::uuid[]);
      creator := (SELECT a.created_by FROM public.fp_assessments a WHERE a.id = v_assessment);
    ELSIF v_individual IS NOT NULL THEN
      regs := public.fp_individual_regulators(v_individual);
      any_mode := true;
      creator := (SELECT fi.created_by FROM public.fp_individuals fi WHERE fi.id = v_individual);
    END IF;
  END IF;

  IF cardinality(COALESCE(regs,'{}'::uuid[])) = 0 THEN
    IF creator IS NOT DISTINCT FROM uid THEN RETURN COALESCE(NEW, OLD); END IF;
    RAISE EXCEPTION 'this record has no regulator and can only be changed by the person who registered it or a Super Administrator'
      USING ERRCODE = '42501';
  END IF;
  IF NOT public.fp_staff_covers(uid, regs, any_mode) THEN
    RAISE EXCEPTION 'this record belongs to a regulator outside your authorised scope' USING ERRCODE = '42501';
  END IF;
  RETURN COALESCE(NEW, OLD);
END $f$;
REVOKE ALL ON FUNCTION public.fp_scope_guard() FROM PUBLIC, anon, authenticated;

-- New records carry their regulator from the start.
CREATE OR REPLACE FUNCTION public.fp_stamp_regulator()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $f$
DECLARE uid uuid := auth.uid(); regs uuid[];
BEGIN
  IF NEW.regulator_id IS NOT NULL THEN RETURN NEW; END IF;
  IF TG_ARGV[0] = 'assessment' THEN
    regs := COALESCE(NULLIF(public.sec_entity_regulators(NEW.licensee_id), '{}'::uuid[]),
                     public.fp_individual_regulators(NEW.individual_id));
    IF cardinality(regs) = 1 THEN NEW.regulator_id := regs[1]; END IF;
  ELSIF TG_ARGV[0] = 'determination' THEN
    regs := public.fp_assessment_regulators(NEW.assessment_id);
    IF cardinality(COALESCE(regs,'{}'::uuid[])) = 1 THEN NEW.regulator_id := regs[1]; END IF;
  ELSIF uid IS NOT NULL AND public.fp_is_staff(uid) AND NOT public.is_super_admin(uid) THEN
    regs := public.sec_user_regulators(uid);
    IF cardinality(regs) = 1 THEN NEW.regulator_id := regs[1]; END IF;
  END IF;
  RETURN NEW;
END $f$;
REVOKE ALL ON FUNCTION public.fp_stamp_regulator() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_fp_a_stamp_regulator ON public.fp_individuals;
CREATE TRIGGER trg_fp_a_stamp_regulator BEFORE INSERT ON public.fp_individuals FOR EACH ROW EXECUTE FUNCTION public.fp_stamp_regulator('individual');
DROP TRIGGER IF EXISTS trg_fp_a_stamp_regulator ON public.fp_assessments;
CREATE TRIGGER trg_fp_a_stamp_regulator BEFORE INSERT ON public.fp_assessments FOR EACH ROW EXECUTE FUNCTION public.fp_stamp_regulator('assessment');
DROP TRIGGER IF EXISTS trg_fp_a_stamp_regulator ON public.fp_determinations;
CREATE TRIGGER trg_fp_a_stamp_regulator BEFORE INSERT ON public.fp_determinations FOR EACH ROW EXECUTE FUNCTION public.fp_stamp_regulator('determination');
DROP TRIGGER IF EXISTS trg_fp_a_stamp_regulator ON public.fp_committees;
CREATE TRIGGER trg_fp_a_stamp_regulator BEFORE INSERT ON public.fp_committees FOR EACH ROW EXECUTE FUNCTION public.fp_stamp_regulator('committee');
DROP TRIGGER IF EXISTS trg_fp_b_scope_guard ON public.fp_individuals;
CREATE TRIGGER trg_fp_b_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.fp_individuals FOR EACH ROW EXECUTE FUNCTION public.fp_scope_guard('individual');
DROP TRIGGER IF EXISTS trg_fp_b_scope_guard ON public.fp_individual_roles;
CREATE TRIGGER trg_fp_b_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.fp_individual_roles FOR EACH ROW EXECUTE FUNCTION public.fp_scope_guard('role');
DROP TRIGGER IF EXISTS trg_fp_b_scope_guard ON public.fp_assessments;
CREATE TRIGGER trg_fp_b_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.fp_assessments FOR EACH ROW EXECUTE FUNCTION public.fp_scope_guard('assessment');
DROP TRIGGER IF EXISTS trg_fp_b_scope_guard ON public.fp_committees;
CREATE TRIGGER trg_fp_b_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.fp_committees FOR EACH ROW EXECUTE FUNCTION public.fp_scope_guard('committee');
DROP TRIGGER IF EXISTS trg_fp_b_scope_guard ON public.fp_committee_members;
CREATE TRIGGER trg_fp_b_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.fp_committee_members FOR EACH ROW EXECUTE FUNCTION public.fp_scope_guard('committee_member');
DROP TRIGGER IF EXISTS trg_fp_b_scope_guard ON public.fp_screening_runs;
CREATE TRIGGER trg_fp_b_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.fp_screening_runs FOR EACH ROW EXECUTE FUNCTION public.fp_scope_guard('by_assessment');
DROP TRIGGER IF EXISTS trg_fp_b_scope_guard ON public.fp_findings;
CREATE TRIGGER trg_fp_b_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.fp_findings FOR EACH ROW EXECUTE FUNCTION public.fp_scope_guard('by_assessment');
DROP TRIGGER IF EXISTS trg_fp_b_scope_guard ON public.fp_manual_screening_tasks;
CREATE TRIGGER trg_fp_b_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.fp_manual_screening_tasks FOR EACH ROW EXECUTE FUNCTION public.fp_scope_guard('by_assessment');
DROP TRIGGER IF EXISTS trg_fp_b_scope_guard ON public.fp_committee_votes;
CREATE TRIGGER trg_fp_b_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.fp_committee_votes FOR EACH ROW EXECUTE FUNCTION public.fp_scope_guard('by_assessment');
DROP TRIGGER IF EXISTS trg_fp_b_scope_guard ON public.fp_determinations;
CREATE TRIGGER trg_fp_b_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.fp_determinations FOR EACH ROW EXECUTE FUNCTION public.fp_scope_guard('by_assessment');
DROP TRIGGER IF EXISTS trg_fp_b_scope_guard ON public.fp_committee_decision_snapshots;
CREATE TRIGGER trg_fp_b_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.fp_committee_decision_snapshots FOR EACH ROW EXECUTE FUNCTION public.fp_scope_guard('by_assessment');
DROP TRIGGER IF EXISTS trg_fp_b_scope_guard ON public.fp_conditions;
CREATE TRIGGER trg_fp_b_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.fp_conditions FOR EACH ROW EXECUTE FUNCTION public.fp_scope_guard('by_determination');
DROP TRIGGER IF EXISTS trg_fp_b_scope_guard ON public.fp_appeals;
CREATE TRIGGER trg_fp_b_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.fp_appeals FOR EACH ROW EXECUTE FUNCTION public.fp_scope_guard('by_determination');
DROP TRIGGER IF EXISTS trg_fp_b_scope_guard ON public.fp_monitoring_events;
CREATE TRIGGER trg_fp_b_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.fp_monitoring_events FOR EACH ROW EXECUTE FUNCTION public.fp_scope_guard('by_determination');
DROP TRIGGER IF EXISTS trg_fp_b_scope_guard ON public.fp_condition_evidence;
CREATE TRIGGER trg_fp_b_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.fp_condition_evidence FOR EACH ROW EXECUTE FUNCTION public.fp_scope_guard('by_determination');
DROP TRIGGER IF EXISTS trg_fp_b_scope_guard ON public.fp_task_evidence;
CREATE TRIGGER trg_fp_b_scope_guard BEFORE INSERT OR UPDATE OR DELETE ON public.fp_task_evidence FOR EACH ROW EXECUTE FUNCTION public.fp_scope_guard('task_evidence');

-- Read rules that relied on the stored regulator column or on "any internal staff".
DROP POLICY IF EXISTS fp_condition_events_read ON public.fp_condition_events;
CREATE POLICY fp_condition_events_read ON public.fp_condition_events FOR SELECT TO authenticated
  USING (public.has_permission(auth.uid(),'fit_and_proper','view')
         AND ((individual_id IS NULL AND public.fp_regulator_visible(regulator_id))
              OR public.can_read_fp_individual(auth.uid(), individual_id)));
DROP POLICY IF EXISTS fp_snapshots_read ON public.fp_committee_decision_snapshots;
CREATE POLICY fp_snapshots_read ON public.fp_committee_decision_snapshots FOR SELECT TO authenticated
  USING (public.has_permission(auth.uid(),'fit_and_proper','view')
         AND public.can_read_fp_assessment(auth.uid(), assessment_id));
DROP POLICY IF EXISTS fp_condition_evidence_read ON public.fp_condition_evidence;
CREATE POLICY fp_condition_evidence_read ON public.fp_condition_evidence FOR SELECT TO authenticated
  USING ((individual_id IS NULL AND public.has_permission(auth.uid(),'fit_and_proper','view') AND public.fp_regulator_visible(regulator_id))
         OR public.can_read_fp_individual(auth.uid(), individual_id));
DROP POLICY IF EXISTS fp_condition_evidence_review ON public.fp_condition_evidence;
CREATE POLICY fp_condition_evidence_review ON public.fp_condition_evidence FOR UPDATE TO authenticated
  USING (public.has_permission(auth.uid(),'fit_and_proper','edit')
         AND ((individual_id IS NULL AND public.fp_regulator_visible(regulator_id)) OR public.can_read_fp_individual(auth.uid(), individual_id)))
  WITH CHECK (public.has_permission(auth.uid(),'fit_and_proper','edit')
         AND ((individual_id IS NULL AND public.fp_regulator_visible(regulator_id)) OR public.can_read_fp_individual(auth.uid(), individual_id)));
DROP POLICY IF EXISTS fp_condition_evidence_write ON public.fp_condition_evidence;
CREATE POLICY fp_condition_evidence_write ON public.fp_condition_evidence FOR INSERT TO authenticated
  WITH CHECK (public.has_permission(auth.uid(),'fit_and_proper','edit')
         AND ((individual_id IS NULL AND public.fp_regulator_visible(regulator_id)) OR public.can_read_fp_individual(auth.uid(), individual_id)));

DROP POLICY IF EXISTS sec_crit01_internal_read ON public.fp_committees;
CREATE POLICY fp_committees_scoped_read ON public.fp_committees FOR SELECT TO authenticated
  USING (public.is_super_admin(auth.uid())
         OR (public.is_internal_staff(auth.uid()) AND public.fp_regulator_visible(regulator_id)));
DROP POLICY IF EXISTS sec_crit01_internal_read ON public.fp_committee_members;
CREATE POLICY fp_committee_members_scoped_read ON public.fp_committee_members FOR SELECT TO authenticated
  USING (public.is_super_admin(auth.uid())
         OR (public.is_internal_staff(auth.uid())
             AND EXISTS (SELECT 1 FROM public.fp_committees c
                          WHERE c.id = fp_committee_members.committee_id AND public.fp_regulator_visible(c.regulator_id))));
DROP POLICY IF EXISTS fp_committee_votes_read ON public.fp_committee_votes;
CREATE POLICY fp_committee_votes_read ON public.fp_committee_votes FOR SELECT TO authenticated
  USING (public.is_super_admin(auth.uid())
         OR ((public.has_permission(auth.uid(),'fit_and_proper','view_all_entities')
              OR EXISTS (SELECT 1 FROM public.fp_committee_members m
                          WHERE m.committee_id = fp_committee_votes.committee_id AND m.user_id = auth.uid() AND m.is_active))
             AND public.fp_staff_covers_assessment(auth.uid(), assessment_id)));
DROP POLICY IF EXISTS "fp person links readable" ON public.fp_individual_party_links;
CREATE POLICY "fp person links readable" ON public.fp_individual_party_links FOR SELECT TO authenticated
  USING (public.is_super_admin(auth.uid())
         OR ((public.has_permission(auth.uid(),'fit_and_proper','view') OR public.has_permission(auth.uid(),'entity_structure','view'))
             AND public.fp_staff_covers_individual(auth.uid(), fp_individual_id)));

CREATE OR REPLACE FUNCTION public.fp_regulator_positions(_individual_id uuid)
 RETURNS TABLE(regulator_id uuid, regulator_name text, determination_id uuid, outcome text, rationale text, determined_by uuid, determined_at timestamp with time zone, effective_from date, condition_count integer, coordination_state text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_distinct integer;
  v_regulators integer;
  v_pending boolean;
  v_state text;
BEGIN
  CREATE TEMP TABLE _fp_pos ON COMMIT DROP AS
  SELECT d.regulator_id, d.id AS determination_id, d.outcome, d.rationale,
         d.determined_by, d.determined_at, d.effective_from
  FROM public.fp_determinations d
  WHERE d.individual_id = _individual_id AND d.is_current;

  SELECT count(DISTINCT p.outcome), count(DISTINCT p.regulator_id) INTO v_distinct, v_regulators FROM _fp_pos p;

  SELECT EXISTS (
    SELECT 1 FROM public.coordination_cases c
    WHERE c.subject_type = 'fp_individual' AND c.subject_id = _individual_id
      AND c.status <> 'closed'
  ) INTO v_pending;

  IF v_regulators <= 1 THEN
    v_state := 'SINGLE_REGULATOR';
  ELSIF v_distinct > 1 THEN
    v_state := CASE WHEN v_pending THEN 'COORDINATION_PENDING' ELSE 'DISAGREEMENT' END;
  ELSE
    v_state := 'ALIGNED';
  END IF;

  RETURN QUERY
  SELECT p.regulator_id,
         r.name::text,
         p.determination_id, p.outcome, p.rationale, p.determined_by,
         p.determined_at, p.effective_from,
         (SELECT count(*)::int FROM public.fp_conditions fc WHERE fc.determination_id = p.determination_id),
         v_state
  FROM _fp_pos p
  LEFT JOIN public.regulators r ON r.id = p.regulator_id
  WHERE public.fp_regulator_visible(p.regulator_id)
  ORDER BY p.determined_at DESC NULLS LAST;
END;
$function$;
CREATE OR REPLACE FUNCTION public.fp_find_duplicate_candidates(_full_name text, _date_of_birth date DEFAULT NULL::date, _national_id text DEFAULT NULL::text, _limit integer DEFAULT 10)
 RETURNS TABLE(id uuid, full_name text, date_of_birth date, national_id text, status text, name_similarity numeric, dob_match boolean, id_match boolean, match_score numeric, match_reason text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT i.id, i.full_name, i.date_of_birth, i.national_id, i.status,
         round(similarity(lower(coalesce(i.full_name,'')), lower(coalesce(_full_name,'')))::numeric, 3) AS name_similarity,
         (_date_of_birth IS NOT NULL AND i.date_of_birth = _date_of_birth) AS dob_match,
         (_national_id IS NOT NULL AND nullif(trim(_national_id),'') IS NOT NULL
            AND lower(trim(i.national_id)) = lower(trim(_national_id))) AS id_match,
         round((
           0.6 * similarity(lower(coalesce(i.full_name,'')), lower(coalesce(_full_name,'')))::numeric
           + CASE WHEN _date_of_birth IS NOT NULL AND i.date_of_birth = _date_of_birth THEN 0.25 ELSE 0 END
           + CASE WHEN _national_id IS NOT NULL AND nullif(trim(_national_id),'') IS NOT NULL
                    AND lower(trim(i.national_id)) = lower(trim(_national_id)) THEN 0.15 ELSE 0 END
         )::numeric, 3) AS match_score,
         concat_ws(' + ',
           CASE WHEN similarity(lower(coalesce(i.full_name,'')), lower(coalesce(_full_name,''))) >= 0.35
                THEN 'similar name' END,
           CASE WHEN _date_of_birth IS NOT NULL AND i.date_of_birth = _date_of_birth THEN 'same date of birth' END,
           CASE WHEN _national_id IS NOT NULL AND nullif(trim(_national_id),'') IS NOT NULL
                     AND lower(trim(i.national_id)) = lower(trim(_national_id)) THEN 'same identifier' END
         ) AS match_reason
  FROM public.fp_individuals i
  WHERE public.fp_staff_covers_individual(auth.uid(), i.id)
    AND (
      similarity(lower(coalesce(i.full_name,'')), lower(coalesce(_full_name,''))) >= 0.35
      OR (_date_of_birth IS NOT NULL AND i.date_of_birth = _date_of_birth)
      OR (_national_id IS NOT NULL AND nullif(trim(_national_id),'') IS NOT NULL
          AND lower(trim(i.national_id)) = lower(trim(_national_id)))
    )
  ORDER BY match_score DESC, i.full_name
  LIMIT greatest(coalesce(_limit,10), 1);
$function$;
CREATE OR REPLACE FUNCTION public.fp_person_identity_queue(_limit integer DEFAULT 200)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE uid uuid := auth.uid(); v_rows jsonb;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE='42501'; END IF;
  IF NOT (public.is_super_admin(uid)
          OR public.has_permission(uid,'fit_and_proper','view')
          OR public.has_permission(uid,'entity_structure','view')) THEN
    RAISE EXCEPTION 'PERMISSION_DENIED' USING ERRCODE='42501';
  END IF;
  IF _limit IS NULL OR _limit < 1 OR _limit > 1000 THEN
    RAISE EXCEPTION 'INVALID_LIMIT' USING ERRCODE='22023';
  END IF;

  SELECT COALESCE(jsonb_agg(r ORDER BY r->>'state', r->>'full_name'), '[]'::jsonb) INTO v_rows
  FROM (
    SELECT jsonb_build_object(
             'fp_individual_id', f.id,
             'full_name', f.full_name,
             'status', f.status,
             'regulator_id', f.regulator_id,
             'candidate_count', c.n,
             'person_party_id', l.person_party_id,
             'match_method', l.match_method,
             'match_category', l.match_category,
             'linked_at', l.linked_at,
             'state', CASE
               WHEN l.person_party_id IS NOT NULL AND l.match_method = 'MANUAL' THEN 'MANUALLY_LINKED'
               WHEN l.person_party_id IS NOT NULL AND conf.n > 0 THEN 'CONFLICT_DETECTED'
               WHEN l.person_party_id IS NOT NULL THEN 'LINKED_DETERMINISTIC'
               WHEN c.n = 1 THEN 'DETERMINISTIC_MATCH_AVAILABLE'
               WHEN c.n > 1 THEN 'AMBIGUOUS_CANDIDATES'
               ELSE 'NO_CANDIDATE' END,
             'reason', CASE WHEN l.person_party_id IS NULL AND c.n = 0
                            THEN 'NO_CANONICAL_IDENTITY_EVIDENCE' ELSE NULL END
           ) AS r
      FROM public.fp_individuals f
      LEFT JOIN public.fp_individual_party_links l ON l.fp_individual_id = f.id
      CROSS JOIN LATERAL (
        SELECT count(*)::int n FROM public.fp_person_link_candidates(f.id)
      ) c
      CROSS JOIN LATERAL (
        SELECT count(*)::int n FROM public.entity_appointments a
         WHERE a.fp_individual_id = f.id
           AND l.person_party_id IS NOT NULL
           AND a.person_party_id <> l.person_party_id
      ) conf
     WHERE public.fp_staff_covers_individual(uid, f.id)
     LIMIT _limit
  ) q;
  RETURN jsonb_build_object('generated_at', now(), 'rows', v_rows);
END $function$;
CREATE OR REPLACE FUNCTION public.fp_assessment_comparison(_assessment_id uuid)
 RETURNS TABLE(check_type text, title text, change_class text, current_severity text, prior_severity text, current_finding_id uuid, prior_finding_id uuid, prior_assessment_id uuid)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_individual uuid;
  v_created timestamptz;
  v_prior uuid;
BEGIN
  SELECT a.individual_id, a.created_at INTO v_individual, v_created
  FROM public.fp_assessments a
  WHERE a.id = _assessment_id
    AND public.fp_staff_covers_assessment(auth.uid(), a.id);
  IF v_individual IS NULL THEN
    RETURN;
  END IF;

  SELECT a.id INTO v_prior
  FROM public.fp_assessments a
  WHERE a.individual_id = v_individual
    AND a.id <> _assessment_id
    AND a.created_at < v_created
  ORDER BY a.created_at DESC
  LIMIT 1;

  RETURN QUERY
  WITH sev AS (
    SELECT * FROM (VALUES ('high',3),('medium',2),('low',1),('none',0)) s(name, rank)
  ),
  cur AS (
    SELECT f.id, coalesce(f.check_type,'other') AS check_type, coalesce(f.title,'(untitled)') AS title,
           coalesce(f.severity,'none') AS severity
    FROM public.fp_findings f WHERE f.assessment_id = _assessment_id
  ),
  pri AS (
    SELECT f.id, coalesce(f.check_type,'other') AS check_type, coalesce(f.title,'(untitled)') AS title,
           coalesce(f.severity,'none') AS severity
    FROM public.fp_findings f WHERE v_prior IS NOT NULL AND f.assessment_id = v_prior
  )
  SELECT coalesce(c.check_type, p.check_type),
         coalesce(c.title, p.title),
         CASE
           WHEN p.id IS NULL THEN 'new'
           WHEN c.id IS NULL THEN 'resolved'
           WHEN (SELECT rank FROM sev WHERE name = c.severity) >
                (SELECT rank FROM sev WHERE name = p.severity) THEN 'worsened'
           WHEN c.severity IS DISTINCT FROM p.severity THEN 'changed'
           ELSE 'unchanged'
         END,
         c.severity, p.severity, c.id, p.id, v_prior
  FROM cur c
  FULL OUTER JOIN pri p ON p.check_type = c.check_type AND p.title = c.title
  ORDER BY 1, 2;
END;
$function$;
