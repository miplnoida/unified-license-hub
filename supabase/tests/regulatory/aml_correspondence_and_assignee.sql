BEGIN;
CREATE OR REPLACE FUNCTION pg_temp.previous_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
 IF auth.uid() IS NULL THEN RETURN NEW; END IF;
 IF TG_OP='INSERT' THEN
  IF NEW.licensee_id IS NOT NULL AND public.is_internal_staff(auth.uid()) AND NOT public.institution_in_scope(auth.uid(),NEW.licensee_id,'case') THEN
   RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
  RETURN NEW;
 END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_in_scope(auth.uid(),OLD.id,true) THEN
  RAISE EXCEPTION 'This conversation belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_can_work(auth.uid(),OLD.id) THEN
  RAISE EXCEPTION 'Your access to conversations is read only.' USING ERRCODE='42501'; END IF;
 IF NEW.assigned_officer_id IS NOT NULL AND NEW.assigned_officer_id IS DISTINCT FROM OLD.assigned_officer_id
    AND NOT public.correspondence_staff_in_scope(NEW.assigned_officer_id,OLD.id,false) THEN
  RAISE EXCEPTION 'The chosen officer is not authorised for this institution. Choose an officer of its regulator.' USING ERRCODE='42501'; END IF;
 IF NEW.licensee_id IS NOT NULL AND NEW.licensee_id IS DISTINCT FROM OLD.licensee_id AND public.is_internal_staff(auth.uid())
    AND NOT public.institution_in_scope(auth.uid(),NEW.licensee_id,'case') THEN
  RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 RETURN NEW;
END $function$;
CREATE TEMP TABLE before_aml (LIKE public.correspondence_threads INCLUDING DEFAULTS);
CREATE TEMP TABLE after_aml (LIKE public.correspondence_threads INCLUDING DEFAULTS);
CREATE TRIGGER original_guard BEFORE INSERT OR UPDATE ON before_aml FOR EACH ROW EXECUTE FUNCTION pg_temp.previous_guard();
CREATE TRIGGER current_guard BEFORE INSERT OR UPDATE ON after_aml FOR EACH ROW EXECUTE FUNCTION public.tg_correspondence_scope_guard();

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
DO $test$
DECLARE u uuid:='00000000-0000-4000-8000-000000000011'; u2 uuid:='00000000-0000-4000-8000-000000000012'; home uuid; crossreg uuid; amlthread uuid; ordinary uuid; outapp uuid;
BEGIN
 SELECT regulator_id INTO home FROM profiles WHERE id=u;
 SELECT id INTO crossreg FROM regulators WHERE id<>home ORDER BY id LIMIT 1;
 INSERT INTO correspondence_threads(subject,sender_name,sender_email,source_type,regulator_id,created_by) VALUES('AML compatibility verification','Roseau Office','aml-compatibility@qa.olras.invalid','aml_assessment',home,u) RETURNING id INTO amlthread;
 INSERT INTO before_aml SELECT * FROM correspondence_threads WHERE id=amlthread;
 INSERT INTO after_aml SELECT * FROM correspondence_threads WHERE id=amlthread;
 PERFORM set_config('request.jwt.claim.sub',u::text,true),set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 INSERT INTO before_aml(subject,sender_name,sender_email,source_type,source_id,created_by) VALUES('AML source-only compatibility','Roseau Office','aml-compatibility@qa.olras.invalid','aml_assessment',gen_random_uuid(),u);
 INSERT INTO after_aml(subject,sender_name,sender_email,source_type,source_id,created_by) VALUES('AML source-only compatibility','Roseau Office','aml-compatibility@qa.olras.invalid','aml_assessment',gen_random_uuid(),u);
 INSERT INTO before_aml(subject,sender_name,sender_email,source_type,regulator_id,created_by) VALUES('AML regulator-only compatibility','Roseau Office','aml-compatibility@qa.olras.invalid','aml_assessment',crossreg,u);
 INSERT INTO after_aml(subject,sender_name,sender_email,source_type,regulator_id,created_by) VALUES('AML regulator-only compatibility','Roseau Office','aml-compatibility@qa.olras.invalid','aml_assessment',crossreg,u);
 UPDATE before_aml SET regulator_id=crossreg,source_id=gen_random_uuid() WHERE id=amlthread;
 UPDATE after_aml SET regulator_id=crossreg,source_id=gen_random_uuid() WHERE id=amlthread;
 IF (SELECT count(*) FROM before_aml)<>3 OR (SELECT count(*) FROM after_aml)<>3 THEN RAISE EXCEPTION 'AML old/current operation outcomes differ'; END IF;
 RAISE NOTICE 'PASS AML old/current guards both allow source-only insert, regulator-only insert and source/regulator update';
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true),set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
 BEGIN INSERT INTO correspondence_threads(subject,sender_name,sender_email,regulator_id,created_by,assigned_officer_id) VALUES('Initial invalid assignee','Roseau Office','assignee-verification@qa.olras.invalid',crossreg,'00000000-0000-4000-8000-000000000001',u); RAISE EXCEPTION 'initial insertion accepted an out-of-scope assignee' USING ERRCODE='XX000'; EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'PASS initial insert checks new assignee scope'; END;
 UPDATE profiles SET regulator_id=crossreg WHERE id=u2;
 BEGIN INSERT INTO correspondence_threads(subject,sender_name,sender_email,created_by,assigned_officer_id) VALUES('Unlinked invalid assignee','Roseau Office','assignee-verification@qa.olras.invalid',u,u2); RAISE EXCEPTION 'unlinked insert accepted unrelated officer' USING ERRCODE='XX000'; EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'PASS unlinked initial assignment rejects unrelated regulator'; END;
 UPDATE profiles SET regulator_id=home WHERE id=u2;
 INSERT INTO correspondence_threads(subject,sender_name,sender_email,created_by,assigned_officer_id) VALUES('Unlinked valid assignee','Roseau Office','assignee-verification@qa.olras.invalid',u,u2);
 RAISE NOTICE 'PASS unlinked initial assignment retains legitimate colleague';
 SELECT a.id INTO outapp FROM applications a WHERE NOT can_read_application(u,a.id) ORDER BY a.id LIMIT 1;
 IF outapp IS NULL THEN RAISE EXCEPTION 'required out-of-scope application fixture missing'; END IF;
 PERFORM set_config('request.jwt.claim.sub',u::text,true),set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 BEGIN UPDATE correspondence_threads SET source_type='application',source_id=outapp WHERE id=amlthread; RAISE EXCEPTION 'AML to non-AML transition bypassed destination scope' USING ERRCODE='XX000'; EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'PASS AML-to-non-AML destination access enforced'; END;
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',true),set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
 INSERT INTO correspondence_threads(subject,sender_name,sender_email,regulator_id,created_by,assigned_officer_id) VALUES('Assignee linkage verification','Roseau Office','assignee-verification@qa.olras.invalid',home,'00000000-0000-4000-8000-000000000001',u2) RETURNING id INTO ordinary;
 BEGIN UPDATE correspondence_threads SET regulator_id=crossreg WHERE id=ordinary; RAISE EXCEPTION 'relink retained an out-of-scope assignee' USING ERRCODE='XX000'; EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'PASS unchanged assignee revalidated on relink'; END;
 BEGIN UPDATE correspondence_threads SET regulator_id=crossreg,assigned_officer_id=u WHERE id=ordinary; RAISE EXCEPTION 'simultaneous relink and assignment used old scope' USING ERRCODE='XX000'; EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'PASS simultaneous new assignee checked against new scope'; END;
 UPDATE profiles SET regulator_id=crossreg WHERE id=u2;
 UPDATE correspondence_threads SET regulator_id=crossreg WHERE id=ordinary;
 IF (SELECT regulator_id FROM correspondence_threads WHERE id=ordinary)<>crossreg THEN RAISE EXCEPTION 'valid new-scope assignee refused'; END IF;
 RAISE NOTICE 'PASS legitimate new-scope assignee accepted';
END $test$;
ROLLBACK;
