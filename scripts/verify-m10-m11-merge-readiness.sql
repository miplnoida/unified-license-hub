\set ON_ERROR_STOP 1
BEGIN;
DO $$
DECLARE a uuid; checks jsonb; _bad int;
BEGIN
 SELECT id INTO a FROM public.supervisory_assessment WHERE id='aa5898ee-fd14-431f-8c88-f0bb7ad67a1c' AND status='submitted';
 IF a IS NULL THEN RAISE NOTICE 'SKIP legacy fixture absent';
 ELSE
  checks:=public.supervisory_assessment_review_blockers_internal(a);
  IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(checks) c WHERE c->>'code'='FACT_PROVENANCE_INCOMPLETE' AND c->>'stage'='BOTH' AND (c->>'blocking')::boolean) THEN
   RAISE EXCEPTION 'FAIL: incomplete legacy source does not block approval and resubmission'; END IF;
  RAISE NOTICE 'PASS: incomplete legacy assessment requires governed correction';
 END IF;
 FOR a IN SELECT id FROM public.supervisory_assessment WHERE status IN ('approved','superseded','closed') LOOP
  IF EXISTS(SELECT 1 FROM jsonb_array_elements(public.supervisory_assessment_review_blockers_internal(a)) c WHERE c->>'code'='FACT_PROVENANCE_INCOMPLETE') THEN
   RAISE EXCEPTION 'FAIL: sealed historical assessment revalidated'; END IF;
 END LOOP;
 RAISE NOTICE 'PASS: historical assessments excluded from new correction blocker';
 IF to_regprocedure('public.post_license_appointment_approval_internal(uuid,uuid,uuid,boolean)') IS NULL OR
    to_regprocedure('public.entity_appointment_recheck_application(uuid)') IS NULL OR
    position('public.post_license_appointment_approval_internal' in pg_get_functiondef('public.apply_entity_change_set(uuid)'::regprocedure))=0 THEN
  RAISE EXCEPTION 'FAIL: main post-licence projection missing'; END IF;
 IF public.post_license_appointment_approval_label(true,true,true,'fit',0,true)<>'APPROVED' OR
    public.post_license_appointment_approval_label(true,true,true,'fit',1,true)<>'PENDING' OR
    public.post_license_appointment_approval_label(true,true,true,'rejected',0,true)<>'PENDING' THEN
  RAISE EXCEPTION 'FAIL: post-licence positive/uncleared/negative determination rule'; END IF;
 RAISE NOTICE 'PASS: shared post-licence projection and approval rules present';
END $$;
ROLLBACK;
