CREATE OR REPLACE FUNCTION public.trg_prudential_assessments_content_write_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  IF current_user NOT IN ('authenticated', 'anon') THEN
    RETURN NEW;
  END IF;
  IF TG_OP = 'INSERT' THEN
    IF NEW.overall_rating IS NOT NULL
       OR COALESCE(NEW.ratings, '{}'::jsonb) <> '{}'::jsonb
       OR NEW.auto_suggested_rating IS NOT NULL
       OR NEW.override_reason IS NOT NULL
       OR COALESCE(NEW.evidence_refs, '[]'::jsonb) <> '[]'::jsonb
       OR COALESCE(NEW.signal_snapshot, '{}'::jsonb) <> '{}'::jsonb
       OR NEW.return_id IS NOT NULL
       OR NEW.return_filing_id IS NOT NULL
       OR NEW.return_filing_version_id IS NOT NULL
       OR NEW.reporting_period_id IS NOT NULL
       OR NEW.supervisory_assessment_id IS NOT NULL
       OR NEW.rationale IS NOT NULL
       OR NEW.conclusion IS NOT NULL
       OR NEW.recommended_response IS NOT NULL
       OR NEW.review_notes IS NOT NULL THEN
      RAISE EXCEPTION 'prudential_assessment_content_via_routine_only' USING ERRCODE = '42501';
    END IF;
  ELSE
    IF NEW.overall_rating IS DISTINCT FROM OLD.overall_rating
       OR NEW.ratings IS DISTINCT FROM OLD.ratings
       OR NEW.auto_suggested_rating IS DISTINCT FROM OLD.auto_suggested_rating
       OR NEW.override_reason IS DISTINCT FROM OLD.override_reason
       OR NEW.evidence_refs IS DISTINCT FROM OLD.evidence_refs
       OR NEW.signal_snapshot IS DISTINCT FROM OLD.signal_snapshot
       OR NEW.return_id IS DISTINCT FROM OLD.return_id
       OR NEW.return_filing_id IS DISTINCT FROM OLD.return_filing_id
       OR NEW.return_filing_version_id IS DISTINCT FROM OLD.return_filing_version_id
       OR NEW.reporting_period_id IS DISTINCT FROM OLD.reporting_period_id
       OR NEW.supervisory_assessment_id IS DISTINCT FROM OLD.supervisory_assessment_id
       OR NEW.entity_id IS DISTINCT FROM OLD.entity_id
       OR NEW.period_start IS DISTINCT FROM OLD.period_start
       OR NEW.period_end IS DISTINCT FROM OLD.period_end
       OR NEW.rationale IS DISTINCT FROM OLD.rationale
       OR NEW.conclusion IS DISTINCT FROM OLD.conclusion
       OR NEW.recommended_response IS DISTINCT FROM OLD.recommended_response
       OR NEW.review_notes IS DISTINCT FROM OLD.review_notes THEN
      RAISE EXCEPTION 'prudential_assessment_content_via_routine_only' USING ERRCODE = '42501';
    END IF;
  END IF;
  RETURN NEW;
END $function$
;
