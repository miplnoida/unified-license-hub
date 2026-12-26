-- Complaint and conduct records can be changed only by staff whose authorised regulators and institutions cover them,
-- whichever command is used. Reading already follows this rule (case_regulator_boundary).
CREATE OR REPLACE FUNCTION public.conduct_record_write_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE u uuid := auth.uid(); r jsonb; n jsonb; comp uuid; ent uuid; reg uuid; inv uuid; ok boolean := true; who uuid; c public.complaints;
BEGIN
  IF u IS NULL OR NOT public.is_internal_staff(u) THEN
    IF TG_OP = 'DELETE' THEN RETURN OLD; END IF; RETURN NEW;
  END IF;
  r := to_jsonb(CASE WHEN TG_OP = 'INSERT' THEN NEW ELSE OLD END);
  IF TG_OP <> 'DELETE' THEN n := to_jsonb(NEW); END IF;
  comp := CASE WHEN TG_TABLE_NAME = 'complaints' THEN (r->>'id')::uuid ELSE (r->>'complaint_id')::uuid END;
  IF comp IS NOT NULL THEN SELECT * INTO c FROM public.complaints WHERE id = comp; END IF;

  IF NOT public.case_scope_open(u) THEN
    IF c.id IS NOT NULL THEN
      ok := public.complaint_read_within_portfolio(u, c.regulator_id, c.licensee_id)
         OR COALESCE(u IN (c.internal_created_by, c.investigator_id, c.complainant_id), false)
         OR (TG_TABLE_NAME LIKE 'conduct\_%' AND c.licensee_id IS NOT NULL AND public.supervision_entity_in_scope(u, c.licensee_id, 'CONDUCT'));
    ELSIF TG_TABLE_NAME LIKE 'conduct\_%' THEN
      ent := COALESCE((r->>'licensee_id')::uuid, (r->>'entity_id')::uuid); reg := (r->>'regulator_id')::uuid; inv := (r->>'investigation_id')::uuid;
      IF ent IS NULL AND inv IS NOT NULL THEN SELECT i.licensee_id INTO ent FROM public.conduct_investigations i WHERE i.id = inv; END IF;
      IF ent IS NULL AND (r->>'finding_id') IS NOT NULL THEN SELECT f.entity_id INTO ent FROM public.conduct_findings f WHERE f.id = (r->>'finding_id')::uuid; END IF;
      IF ent IS NULL AND (r->>'signal_id') IS NOT NULL THEN SELECT x.licensee_id, COALESCE(reg, x.regulator_id) INTO ent, reg FROM public.conduct_signals x WHERE x.id = (r->>'signal_id')::uuid; END IF;
      IF ent IS NULL AND (r->>'alert_id') IS NOT NULL THEN SELECT x.licensee_id, COALESCE(reg, x.regulator_id) INTO ent, reg FROM public.conduct_alerts x WHERE x.id = (r->>'alert_id')::uuid; END IF;
      IF ent IS NULL AND (r->>'cluster_id') IS NOT NULL THEN SELECT x.licensee_id, COALESCE(reg, x.regulator_id) INTO ent, reg FROM public.conduct_clusters x WHERE x.id = (r->>'cluster_id')::uuid; END IF;
      IF ent IS NOT NULL THEN
        ok := public.supervision_entity_in_scope(u, ent, 'CONDUCT') OR public.module_entity_in_scope(u, ent, ARRAY['complaint_management'])
           OR COALESCE(u::text IN (r->>'opened_by', r->>'assigned_investigator'), false) AND TG_OP <> 'INSERT';
      ELSIF reg IS NOT NULL THEN
        ok := reg = ANY (public.module_staff_regulators(u, public.supervision_modules('CONDUCT'))) OR reg = ANY (public.module_staff_regulators(u, ARRAY['complaint_management']));
      END IF;
    END IF;
    IF NOT COALESCE(ok, false) THEN
      RAISE EXCEPTION 'not_authorized: this record is outside your regulator or responsibilities' USING ERRCODE = '42501';
    END IF;
  END IF;

  -- The person the work is given to must be covered as well.
  IF n IS NOT NULL THEN
    who := CASE TG_TABLE_NAME WHEN 'complaint_investigation_tasks' THEN (n->>'owner_id')::uuid WHEN 'complaints' THEN (n->>'investigator_id')::uuid
                              WHEN 'conduct_investigations' THEN (n->>'assigned_investigator')::uuid END;
    IF who IS NOT NULL AND who <> u AND (TG_OP = 'INSERT' OR who::text IS DISTINCT FROM CASE TG_TABLE_NAME WHEN 'complaint_investigation_tasks' THEN r->>'owner_id' WHEN 'complaints' THEN r->>'investigator_id' ELSE r->>'assigned_investigator' END)
       AND NOT public.is_super_admin(who) THEN
      IF NOT public.is_internal_staff(who)
         OR (TG_TABLE_NAME = 'conduct_investigations' AND (n->>'licensee_id') IS NOT NULL AND NOT public.supervision_entity_in_scope(who, (n->>'licensee_id')::uuid, 'CONDUCT'))
         OR (TG_TABLE_NAME = 'complaint_investigation_tasks' AND c.id IS NOT NULL AND NOT public.complaint_read_within_portfolio(who, c.regulator_id, c.licensee_id))
         OR (TG_TABLE_NAME = 'complaints' AND NOT public.complaint_read_within_portfolio(who, (n->>'regulator_id')::uuid, (n->>'licensee_id')::uuid)) THEN
        RAISE EXCEPTION 'invalid_assignee: the chosen person is not responsible for this work' USING ERRCODE = '22023';
      END IF;
    END IF;
  END IF;
  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END $function$;
REVOKE ALL ON FUNCTION public.conduct_record_write_guard() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER aa_conduct_record_write_guard BEFORE UPDATE OR DELETE ON public.complaints FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_jurisdiction_assessments FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_respondents FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_parties FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_escalation_log FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_evidence FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_allegations FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_contact_preferences FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_investigation_tasks FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_jurisdiction_factors FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_representations FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_reconsiderations FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_investigation_plans FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_correspondence FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_escalation_cases FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_closure_reviews FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_intake_details FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_jurisdiction_info_requests FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_outcomes FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_triage_evaluations FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_redress FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_referrals FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_vulnerability_assessments FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.complaint_rfis FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.conduct_actions FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.conduct_alerts FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.conduct_clusters FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.conduct_cluster_members FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.conduct_emerging_risk_records FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.conduct_evidence FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.conduct_findings FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.conduct_interviews FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.conduct_investigation_closures FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.conduct_investigations FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.conduct_monitoring_results FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.conduct_post_closure_monitoring FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.conduct_signals FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.conduct_signal_alert_links FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.conduct_signal_events FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.conduct_signal_evidence FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.conduct_signal_sources FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.conduct_supervision_annotations FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();
CREATE TRIGGER aa_conduct_record_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.conduct_intelligence_reports FOR EACH ROW EXECUTE FUNCTION public.conduct_record_write_guard();

-- The responsible officer of a finding must be covered by the institution's regulator; seeing every institution is not enough.
CREATE OR REPLACE FUNCTION public.supervisory_finding_owner_eligible(_officer uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _officer IS NOT NULL
     AND public.is_internal_staff(_officer)
     AND EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _officer AND p.status = 'active')
     AND public.has_any_permission(_officer, ARRAY['supervisory_spine.approve','prudential_supervision.initiate_supervisory_action'])
     AND public.supervisory_entity_scope_permits(_officer, _entity_id)
     AND (_entity_id IS NULL OR public.supervision_entity_in_scope(_officer, _entity_id, 'PRUDENTIAL') OR public.supervision_entity_in_scope(_officer, _entity_id, 'CONDUCT'));
$function$;
