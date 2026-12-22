-- Modules 12-13: server rules for the final-report step, institution access to released
-- examination reports, examination figures on the institution overview, independent report approval and regulator scope of findings and
-- thematic reviews. Everything runs inside one transaction that is rolled back, against
-- the invented m1213 QA accounts and institutions of a draft (never production data).
-- Run: psql -v ON_ERROR_STOP=1 -f scripts/verify-m1213-examination-rules.sql
\set QUIET on
BEGIN;
CREATE TEMP TABLE _u ON COMMIT DROP AS
  SELECT replace(split_part(email,'@',1),'m1213-','') k, id FROM public.profiles WHERE email LIKE 'm1213-%@qa.olras.invalid';
CREATE TEMP TABLE _e ON COMMIT DROP AS
  SELECT CASE WHEN name LIKE 'Meridian%' THEN 'meridian' ELSE 'coral' END k, id FROM public.licensees
   WHERE name IN ('Meridian Commercial Bank Limited','Coral Harbour Bank Limited');
CREATE TEMP TABLE _x(k text PRIMARY KEY, id uuid) ON COMMIT DROP;

DO $$
DECLARE m uuid; c uuid; f uuid; t uuid;
BEGIN
  IF (SELECT count(*) FROM _u) < 15 OR (SELECT count(*) FROM _e) < 2 THEN
    RAISE EXCEPTION 'fixtures missing: apply the m1213 QA accounts and institutions first';
  END IF;
  INSERT INTO public.examinations (entity_id, title, examination_type, engagement_type, stage, domain_code, lead_examiner_id, origin_provenance)
  VALUES ((SELECT id FROM _e WHERE k='meridian'), 'Server rule check - Meridian', 'OFFSITE_REVIEW', 'OFFSITE_REVIEW', 'management_response', 'PRUDENTIAL', (SELECT id FROM _u WHERE k='ex2'), 'GOVERNED')
  RETURNING id INTO m;
  INSERT INTO public.examinations (entity_id, title, examination_type, engagement_type, stage, domain_code, lead_examiner_id, origin_provenance)
  VALUES ((SELECT id FROM _e WHERE k='coral'), 'Server rule check - Coral Harbour', 'OFFSITE_REVIEW', 'OFFSITE_REVIEW', 'closed', 'PRUDENTIAL', (SELECT id FROM _u WHERE k='ex1'), 'GOVERNED')
  RETURNING id INTO c;
  INSERT INTO _x VALUES ('meridian', m), ('coral', c);
  -- Meridian: an issued draft-type report, an issued final report and a newer final report still in draft
  INSERT INTO public.examination_reports (examination_id, report_type, version, title, content, status, prepared_by, approved_by, issued_at, management_response)
  VALUES (m, 'draft', 1, 'Draft for management response', 'DRAFT-TEXT', 'issued', (SELECT id FROM _u WHERE k='ex2'), (SELECT id FROM _u WHERE k='is1'), now(), 'INTERNAL-RESPONSE-NOTE'),
         (m, 'final', 1, 'Meridian final report', 'MERIDIAN-FINAL', 'issued', (SELECT id FROM _u WHERE k='ex2'), (SELECT id FROM _u WHERE k='is1'), now(), NULL),
         (m, 'final', 2, 'Meridian final report - revision in progress', 'UNISSUED-TEXT', 'draft', (SELECT id FROM _u WHERE k='ex2'), NULL, NULL, NULL),
         (m, 'draft', 2, 'Second draft - approved, not yet issued', 'APPROVED-NOT-ISSUED', 'approved', (SELECT id FROM _u WHERE k='ex2'), (SELECT id FROM _u WHERE k='is1'), NULL, NULL),
         (c, 'final', 1, 'Coral Harbour final report', 'CORAL-FINAL', 'issued', (SELECT id FROM _u WHERE k='ex1'), (SELECT id FROM _u WHERE k='is1'), now(), NULL);
  -- a confidential draft finding the lead examiner cannot open, with no corrective action yet
  INSERT INTO public.supervisory_finding (reference, entity_id, domain_code, title, confidentiality, status, source_kind, examination_id, created_by)
  VALUES ('SF-TEST-M1213-1', (SELECT id FROM _e WHERE k='meridian'), 'PRUDENTIAL', 'Confidential draft finding', 'CONFIDENTIAL', 'DRAFT', 'OFFSITE_REVIEW', m, (SELECT id FROM _u WHERE k='ps1'))
  RETURNING id INTO f;
  INSERT INTO _x VALUES ('finding', f);
  INSERT INTO public.thematic_reviews (title, regulator_id, created_by, lead_officer_id, status)
  VALUES ('Server rule check - thematic', (SELECT regulator_id FROM public.profiles WHERE id=(SELECT id FROM _u WHERE k='ps1')), (SELECT id FROM _u WHERE k='ps1'), (SELECT id FROM _u WHERE k='ps1'), 'draft')
  RETURNING id INTO t;
  INSERT INTO _x VALUES ('thematic', t);
END $$;

-- helper pattern: act as a signed-in user for the rest of the transaction
CREATE TEMP TABLE _r(n int GENERATED ALWAYS AS IDENTITY, name text, ok boolean, detail text) ON COMMIT DROP;

DO $$
DECLARE msg text; n int; txt text;
BEGIN
  -- 1. final-report step refused while a (hidden) finding has no corrective action
  PERFORM set_config('request.jwt.claims', json_build_object('sub',(SELECT id FROM _u WHERE k='ex2'),'role','authenticated')::text, true);
  BEGIN
    PERFORM public.examination_transition_stage((SELECT id FROM _x WHERE k='meridian'), 'final_report', NULL);
    msg := 'ALLOWED';
  EXCEPTION WHEN OTHERS THEN msg := SQLERRM; END;
  INSERT INTO _r(name, ok, detail) VALUES ('final-report step refused: finding without corrective action', msg LIKE 'findings_without_remediation%', msg);

  -- 2. an officer of another regulator cannot move the examination at all
  PERFORM set_config('request.jwt.claims', json_build_object('sub',(SELECT id FROM _u WHERE k='oos'),'role','authenticated')::text, true);
  BEGIN
    PERFORM public.examination_transition_stage((SELECT id FROM _x WHERE k='meridian'), 'cancelled', 'Scope check');
    msg := 'ALLOWED';
  EXCEPTION WHEN OTHERS THEN msg := SQLERRM; END;
  INSERT INTO _r(name, ok, detail) VALUES ('stage change refused for an officer of another regulator', msg ~* 'not_authori|outside', msg);

  -- 3. accepted once the finding has a corrective action
  PERFORM set_config('request.jwt.claims', '', true);
  INSERT INTO public.supervisory_remediation_action (reference, finding_id, entity_id, domain_code, description)
  VALUES ('RA-TEST-M1213-1', (SELECT id FROM _x WHERE k='finding'), (SELECT id FROM _e WHERE k='meridian'), 'PRUDENTIAL', 'Corrective action for the rule check');
  PERFORM set_config('request.jwt.claims', json_build_object('sub',(SELECT id FROM _u WHERE k='ex2'),'role','authenticated')::text, true);
  BEGIN
    PERFORM public.examination_transition_stage((SELECT id FROM _x WHERE k='meridian'), 'final_report', NULL);
    msg := (SELECT stage FROM public.examinations WHERE id=(SELECT id FROM _x WHERE k='meridian'));
  EXCEPTION WHEN OTHERS THEN msg := SQLERRM; END;
  INSERT INTO _r(name, ok, detail) VALUES ('final-report step accepted once every finding has a corrective action', msg = 'final_report', msg);

  -- 4. a workpaper awaiting sign-off also refuses the step
  PERFORM set_config('request.jwt.claims', '', true);
  UPDATE public.examinations SET stage='management_response' WHERE id=(SELECT id FROM _x WHERE k='meridian');
  INSERT INTO public.examination_workpapers (examination_id, area) VALUES ((SELECT id FROM _x WHERE k='meridian'), 'Credit risk');
  PERFORM set_config('request.jwt.claims', json_build_object('sub',(SELECT id FROM _u WHERE k='ex2'),'role','authenticated')::text, true);
  BEGIN
    PERFORM public.examination_transition_stage((SELECT id FROM _x WHERE k='meridian'), 'final_report', NULL);
    msg := 'ALLOWED';
  EXCEPTION WHEN OTHERS THEN msg := SQLERRM; END;
  INSERT INTO _r(name, ok, detail) VALUES ('final-report step refused: workpaper awaiting sign-off', msg LIKE 'workpapers_pending_review%', msg);

  -- 5-8. institution access to issued reports
  PERFORM set_config('request.jwt.claims', json_build_object('sub',(SELECT id FROM _u WHERE k='inst3'),'role','authenticated')::text, true);
  -- other issued final reports of the same institution may already exist in the draft; none may belong elsewhere
  SELECT count(*) FILTER (WHERE entity_id <> (SELECT id FROM _e WHERE k='meridian')), string_agg(coalesce(content,''), '|') INTO n, txt FROM public.entity_examination_reports();
  INSERT INTO _r(name, ok, detail) VALUES ('Meridian user reads only the issued final report of Meridian',
    n = 0 AND txt LIKE '%MERIDIAN-FINAL%' AND txt NOT LIKE '%CORAL-FINAL%' AND txt NOT LIKE '%UNISSUED-TEXT%' AND txt NOT LIKE '%DRAFT-TEXT%', n || ' foreign row(s): ' || coalesce(txt,''));
  PERFORM set_config('request.jwt.claims', json_build_object('sub',(SELECT id FROM _u WHERE k='inst2'),'role','authenticated')::text, true);
  -- other issued final reports of the same institution may already exist in the draft; none may belong elsewhere
  SELECT count(*) FILTER (WHERE entity_id <> (SELECT id FROM _e WHERE k='coral')), string_agg(coalesce(content,''), '|') INTO n, txt FROM public.entity_examination_reports();
  INSERT INTO _r(name, ok, detail) VALUES ('Coral Harbour user reads only the issued final report of Coral Harbour',
    n = 0 AND txt LIKE '%CORAL-FINAL%' AND txt NOT LIKE '%MERIDIAN-FINAL%' AND txt NOT LIKE '%UNISSUED-TEXT%' AND txt NOT LIKE '%DRAFT-TEXT%', n || ' foreign row(s): ' || coalesce(txt,''));
  PERFORM set_config('request.jwt.claims', json_build_object('sub',(SELECT id FROM _u WHERE k='inst1'),'role','authenticated')::text, true);
  SELECT count(*) INTO n FROM public.entity_examination_reports();
  INSERT INTO _r(name, ok, detail) VALUES ('user of a third institution reads no report', n = 0, n || ' row(s)');
  PERFORM set_config('request.jwt.claims', '', true);
  SELECT count(*) INTO n FROM public.entity_examination_reports();
  INSERT INTO _r(name, ok, detail) VALUES ('signed-out caller reads no report', n = 0, n || ' row(s)');
  INSERT INTO _r(name, ok, detail)
  SELECT 'institution report routine exposes no review, response or file fields',
         NOT EXISTS (SELECT 1 FROM unnest(p.proargnames) a WHERE a ~ '(prepared|reviewed|approved|management_response|file_upload|status)'),
         array_to_string(p.proargnames, ',')
    FROM pg_proc p WHERE p.oid = 'public.entity_examination_reports()'::regprocedure;
  INSERT INTO _r(name, ok, detail)
  SELECT 'signed-out visitors cannot call the institution report routine', NOT has_function_privilege('anon', 'public.entity_examination_reports()', 'EXECUTE'), '';

  -- reports formally released to the institution: issued for management response, or issued final
  PERFORM set_config('request.jwt.claims', json_build_object('sub',(SELECT id FROM _u WHERE k='inst3'),'role','authenticated')::text, true);
  SELECT count(*) FILTER (WHERE entity_id <> (SELECT id FROM _e WHERE k='meridian')), string_agg(report_type || ':' || coalesce(content,''), '|') INTO n, txt FROM public.entity_examination_released_reports();
  INSERT INTO _r(name, ok, detail) VALUES ('Meridian user reads the report issued for management response and the issued final report of Meridian only',
    n = 0 AND txt LIKE '%draft:DRAFT-TEXT%' AND txt LIKE '%final:MERIDIAN-FINAL%' AND txt NOT LIKE '%CORAL-FINAL%', n || ' foreign row(s): ' || coalesce(txt,''));
  INSERT INTO _r(name, ok, detail) VALUES ('working drafts stay hidden: unissued revision and approved-but-not-issued report are not returned',
    txt NOT LIKE '%UNISSUED-TEXT%' AND txt NOT LIKE '%APPROVED-NOT-ISSUED%' AND txt NOT LIKE '%INTERNAL-RESPONSE-NOTE%', coalesce(txt,''));
  PERFORM set_config('request.jwt.claims', json_build_object('sub',(SELECT id FROM _u WHERE k='inst2'),'role','authenticated')::text, true);
  SELECT count(*) FILTER (WHERE entity_id <> (SELECT id FROM _e WHERE k='coral')), string_agg(coalesce(content,''), '|') INTO n, txt FROM public.entity_examination_released_reports();
  INSERT INTO _r(name, ok, detail) VALUES ('Coral Harbour user reads no released report of Meridian',
    n = 0 AND txt LIKE '%CORAL-FINAL%' AND txt NOT LIKE '%DRAFT-TEXT%' AND txt NOT LIKE '%MERIDIAN-FINAL%', n || ' foreign row(s): ' || coalesce(txt,''));
  PERFORM set_config('request.jwt.claims', json_build_object('sub',(SELECT id FROM _u WHERE k='inst1'),'role','authenticated')::text, true);
  SELECT count(*) INTO n FROM public.entity_examination_released_reports();
  INSERT INTO _r(name, ok, detail) VALUES ('user of a third institution reads no released report', n = 0, n || ' row(s)');
  PERFORM set_config('request.jwt.claims', json_build_object('sub',(SELECT id FROM _u WHERE k='ps1'),'role','authenticated')::text, true);
  SELECT count(*) INTO n FROM public.entity_examination_released_reports();
  INSERT INTO _r(name, ok, detail) VALUES ('regulator staff get nothing from the institution routine', n = 0, n || ' row(s)');
  PERFORM set_config('request.jwt.claims', '', true);
  SELECT count(*) INTO n FROM public.entity_examination_released_reports();
  INSERT INTO _r(name, ok, detail) VALUES ('signed-out caller reads no released report', n = 0, n || ' row(s)');
  INSERT INTO _r(name, ok, detail)
  SELECT 'released-report routine exposes no review, response or file fields and is closed to signed-out visitors',
         NOT EXISTS (SELECT 1 FROM unnest(p.proargnames) a WHERE a ~ '(prepared|reviewed|approved|management_response|file_upload|status)')
         AND NOT has_function_privilege('anon', p.oid, 'EXECUTE'),
         array_to_string(p.proargnames, ',')
    FROM pg_proc p WHERE p.oid = 'public.entity_examination_released_reports()'::regprocedure;

  -- institution overview: examination figures follow the examination and finding read rules
  FOR msg IN SELECT k FROM _u WHERE k IN ('oos','pa2') LOOP
    PERFORM set_config('request.jwt.claims', json_build_object('sub',(SELECT id FROM _u WHERE k=msg),'role','authenticated')::text, true);
    txt := (public.entity360_section((SELECT id FROM _e WHERE k='meridian'), 'examinations', NULL, 100, 0)->'rows')::text;
    INSERT INTO _r(name, ok, detail) VALUES ('overview: officer under another regulator gets no examination of Meridian (' || msg || ')', txt = '[]', left(txt, 120));
    BEGIN txt := coalesce((public.entity360_overview((SELECT id FROM _e WHERE k='meridian'))->'examinations')::text, 'no examinations figures');
    EXCEPTION WHEN OTHERS THEN txt := 'no examinations figures'; END;
    INSERT INTO _r(name, ok, detail) VALUES ('overview: officer under another regulator gets no examination figures of Meridian (' || msg || ')', txt = 'no examinations figures', txt);
  END LOOP;
  PERFORM set_config('request.jwt.claims', json_build_object('sub',(SELECT id FROM _u WHERE k='ro'),'role','authenticated')::text, true);
  txt := public.entity360_section((SELECT id FROM _e WHERE k='meridian'), 'examinations', NULL, 100, 0)::text;
  INSERT INTO _r(name, ok, detail) VALUES ('overview: read-only officer (no supervision view permission) is not given the examinations section', txt LIKE '%"allowed": false%', left(txt, 120));
  -- the test examination carries one confidential draft finding written by the supervisor
  PERFORM set_config('request.jwt.claims', json_build_object('sub',(SELECT id FROM _u WHERE k='ps1'),'role','authenticated')::text, true);
  SELECT (x->>'open_findings')::int INTO n FROM jsonb_array_elements(public.entity360_section((SELECT id FROM _e WHERE k='meridian'), 'examinations', NULL, 100, 0)->'rows') x WHERE x->>'id' = (SELECT id::text FROM _x WHERE k='meridian');
  INSERT INTO _r(name, ok, detail) VALUES ('overview: responsible supervisor sees the examination with its confidential finding counted', n = 1, coalesce(n::text, 'examination not listed'));
  PERFORM set_config('request.jwt.claims', json_build_object('sub',(SELECT id FROM _u WHERE k='ex2'),'role','authenticated')::text, true);
  SELECT (x->>'open_findings')::int INTO n FROM jsonb_array_elements(public.entity360_section((SELECT id FROM _e WHERE k='meridian'), 'examinations', NULL, 100, 0)->'rows') x WHERE x->>'id' = (SELECT id::text FROM _x WHERE k='meridian');
  INSERT INTO _r(name, ok, detail) VALUES ('overview: lead examiner sees the examination; the confidential finding he cannot open is not counted', n = 0, coalesce(n::text, 'examination not listed'));
  PERFORM set_config('request.jwt.claims', '', true);

  -- 9. a report cannot be approved by the person who prepared it
  BEGIN
    UPDATE public.examination_reports SET approved_by = prepared_by, status='approved'
     WHERE examination_id=(SELECT id FROM _x WHERE k='meridian') AND version=2 AND report_type='final';
    msg := 'ALLOWED';
  EXCEPTION WHEN OTHERS THEN msg := SQLERRM; END;
  INSERT INTO _r(name, ok, detail) VALUES ('examination report approval by its preparer refused', msg LIKE 'report_approver_must_differ_from_preparer%', msg);

  -- 10-12. regulator scope of prudential findings
  INSERT INTO _r(name, ok, detail)
  SELECT 'prudential finding: officer of another regulator out of scope (' || k || ')',
         NOT public.supervisory_finding_entity_scope_allows(u.id, (SELECT id FROM _e WHERE k='meridian'), 'PRUDENTIAL'), ''
    FROM _u u WHERE u.k IN ('pa2','oos','cv');
  INSERT INTO _r(name, ok, detail)
  SELECT 'prudential finding: responsible officer in scope (' || k || ')',
         public.supervisory_finding_entity_scope_allows(u.id, (SELECT id FROM _e WHERE k='meridian'), 'PRUDENTIAL'), ''
    FROM _u u WHERE u.k IN ('ps1','ex2','is1');

  -- 13-14. regulator scope of thematic reviews
  INSERT INTO _r(name, ok, detail)
  SELECT 'thematic review: viewer under another regulator out of scope (' || k || ')',
         NOT public.thematic_review_in_scope(u.id, (SELECT id FROM _x WHERE k='thematic')), ''
    FROM _u u WHERE u.k IN ('cv','pa2','inst1');
  INSERT INTO _r(name, ok, detail)
  SELECT 'thematic review: officer of the same regulator in scope', public.thematic_review_in_scope(u.id, (SELECT id FROM _x WHERE k='thematic')), ''
    FROM _u u WHERE u.k = 'ps1';
END $$;

\set QUIET off
\pset format unaligned
\pset fieldsep ' | '
\pset tuples_only on
SELECT CASE WHEN ok THEN 'PASS' ELSE 'FAIL' END, name, coalesce(nullif(detail,''),'-') FROM _r ORDER BY n;
SELECT 'RESULT', count(*) FILTER (WHERE ok) || ' of ' || count(*) || ' passed' FROM _r;
DO $$ BEGIN IF EXISTS (SELECT 1 FROM _r WHERE NOT ok) THEN RAISE EXCEPTION 'm1213 server rule checks failed'; END IF; END $$;
ROLLBACK;
