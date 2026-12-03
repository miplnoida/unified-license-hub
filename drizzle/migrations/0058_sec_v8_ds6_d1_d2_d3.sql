-- Approval package v8 (owner approval 2026-12-03 09:19 UTC): DS-6, D2, D3, D1.
-- Rollback (never re-opens access to ordinary accounts):
--   DS-6: none that restores direct inserts; a faulty routine is replaced by a corrected one.
--   D2/D3: DROP the new policies (tables then readable by service_role only).
--   D1: REVOKE EXECUTE ON FUNCTION public.classification_dependency_impact(text, uuid) FROM PUBLIC, anon, authenticated;

-- ---------- DS-6: complaint_closure_reviews direct insert closed ----------
DROP POLICY IF EXISTS ccr_insert ON public.complaint_closure_reviews;
REVOKE ALL ON public.complaint_closure_reviews FROM anon, authenticated;
GRANT SELECT ON public.complaint_closure_reviews TO authenticated;

-- ---------- D2: methodology question rules ----------
DROP POLICY IF EXISTS "Signed-in staff read question rules" ON public.supervisory_methodology_question_rule;
REVOKE ALL ON public.supervisory_methodology_question_rule FROM anon, authenticated;
GRANT SELECT ON public.supervisory_methodology_question_rule TO authenticated;
CREATE POLICY "Supervisory staff read question rules" ON public.supervisory_methodology_question_rule
  FOR SELECT TO authenticated
  USING (public.is_super_admin(auth.uid()) OR public.has_any_permission(auth.uid(),
    ARRAY['supervisory_spine.view','prudential_supervision.view','market_conduct.run_conduct_analytics','aml_supervision.view']));

-- ---------- D3: evidence basis types ----------
DROP POLICY IF EXISTS "evidence basis types are readable by signed-in staff" ON public.supervisory_evidence_basis_type;
REVOKE ALL ON public.supervisory_evidence_basis_type FROM anon, authenticated;
GRANT SELECT ON public.supervisory_evidence_basis_type TO authenticated;
CREATE POLICY "Supervisory staff read evidence basis types" ON public.supervisory_evidence_basis_type
  FOR SELECT TO authenticated
  USING (public.is_super_admin(auth.uid()) OR public.has_any_permission(auth.uid(),
    ARRAY['supervisory_spine.view','prudential_supervision.view','market_conduct.run_conduct_analytics','aml_supervision.view']));

-- ---------- Routine bodies: exact in-place amendments, each asserted ----------
DO $mig$
DECLARE d text; n text;
BEGIN
  -- D2 alternate path: listing routine only checked "signed in".
  d := pg_get_functiondef('public.supervisory_methodology_question_rules(uuid)'::regprocedure);
  n := regexp_replace(d, 'AND\s+auth\.uid\(\)\s+IS\s+NOT\s+NULL',
    $r$AND (public.is_super_admin(auth.uid()) OR public.has_any_permission(auth.uid(), ARRAY['supervisory_spine.view','prudential_supervision.view','market_conduct.run_conduct_analytics','aml_supervision.view']))$r$);
  IF n = d THEN RAISE EXCEPTION 'D2: listing routine guard not found'; END IF;
  EXECUTE n;

  -- D1: caller check (service callers without a user are trusted; internal status routines already require settings.edit).
  d := pg_get_functiondef('public.classification_dependency_impact(text, uuid)'::regprocedure);
  n := regexp_replace(d, 'BEGIN\s+v_col := CASE',
    $r$BEGIN
  IF auth.uid() IS NOT NULL AND NOT (public.is_super_admin(auth.uid())
       OR public.has_permission(auth.uid(), 'settings', 'view')
       OR public.has_permission(auth.uid(), 'settings', 'edit')) THEN
    RAISE EXCEPTION 'not authorised' USING ERRCODE = '42501';
  END IF;
  v_col := CASE$r$);
  IF n = d THEN RAISE EXCEPTION 'D1: routine anchor not found'; END IF;
  EXECUTE n;

  -- DS-6 alternate path: quality-review decisions only through complaint_qa_record (separation of duties).
  d := pg_get_functiondef('public.complaint_record_closure_review(uuid,text,text,text,text,text,boolean,boolean,uuid)'::regprocedure);
  n := regexp_replace(d, $re$IF\s+_decision\s+NOT\s+IN\s+\('closure_proposed','qa_approved','qa_returned','closed'\)$re$,
    $r$IF _decision NOT IN ('closure_proposed','closed')$r$);
  IF n = d THEN RAISE EXCEPTION 'DS-6: decision list not found'; END IF;
  EXECUTE n;
END $mig$;

REVOKE EXECUTE ON FUNCTION public.classification_dependency_impact(text, uuid) FROM PUBLIC, anon;