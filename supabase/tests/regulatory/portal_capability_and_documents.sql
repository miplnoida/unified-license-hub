-- Rollback-only: a portal right counts only for the person's own institution, a complainant keeps their own complaint,
-- an uploaded document follows the record it was filed on, and prudential staff can run and read their own examination.
BEGIN;
\ir _own_people.sql
CREATE FUNCTION pg_temp.act_as(u uuid) RETURNS void LANGUAGE sql AS $$ SELECT set_config('request.jwt.claim.sub',u::text,true),set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true) $$;
DO $$
DECLARE r1 uuid:=pg_temp.own_regulator('Regulator one'); r2 uuid:=pg_temp.own_regulator('Regulator two'); s1 uuid:=pg_temp.own_sector('Banking',r1); s2 uuid:=pg_temp.own_sector('Leasing',r2);
 sa uuid:='00000000-0000-4000-8000-000000000001'; an uuid:='00000000-0000-4000-8000-000000001401'; src uuid:='00000000-0000-4000-8000-000000001421';
 usr uuid:=pg_temp.clone_person(src,NULL,'institution-one-user'); lead uuid:=pg_temp.clone_person(an,r1,'lead'); mate uuid:=pg_temp.clone_person(an,r1,'not-on-team'); far uuid:=pg_temp.clone_person(an,r2,'other-regulator');
 e1 uuid; e2 uuid; l2 uuid; a2 uuid; x uuid; q uuid; cap text;
BEGIN
 DELETE FROM user_roles WHERE user_id=usr; INSERT INTO user_roles(user_id,role) VALUES(usr,'licensee_primary');
 INSERT INTO licensees(name,sector_id,status) VALUES('P One Ltd',s1,'active') RETURNING id INTO e1; INSERT INTO licensees(name,sector_id,status) VALUES('P Two Ltd',s2,'active') RETURNING id INTO e2;
 UPDATE profiles SET licensee_id=e1,user_type='primary',role='licensee_primary' WHERE id=usr;
 INSERT INTO licenses(holder_id,license_type,sector_id,regulator_id,license_number) VALUES(e2,'Lessor',s2,r2,'P-L2') RETURNING id INTO l2;
 PERFORM pg_temp.act_as(usr);
 FOREACH cap IN ARRAY ARRAY['can_view_status','can_submit','can_respond_rfi','can_upload_documents'] LOOP
  IF NOT sec_has_permission(usr,'licensing',CASE cap WHEN 'can_view_status' THEN 'view_status' WHEN 'can_submit' THEN 'submit' WHEN 'can_respond_rfi' THEN 'respond_rfi' ELSE 'upload_documents' END) THEN CONTINUE; END IF;
  IF NOT has_portal_capability(usr,e1,'licensing',cap) OR NOT has_portal_capability(usr,NULL,'licensing',cap) THEN RAISE EXCEPTION 'own institution lost %',cap; END IF;
  IF has_portal_capability(usr,e2,'licensing',cap) OR external_can_access_license(usr,l2,cap) THEN RAISE EXCEPTION 'another institution accepted for %',cap; END IF;
 END LOOP;
 IF NOT has_portal_capability(usr,e1,'licensing','can_view_status') THEN RAISE EXCEPTION 'nothing was checked'; END IF;
 IF external_can_access_complaint_values(usr,usr,e2,'can_view_status') IS DISTINCT FROM has_portal_capability(usr,NULL,'complaints','can_view_status') THEN RAISE EXCEPTION 'complainant lost their own complaint'; END IF;
 IF external_can_access_complaint_values(usr,sa,e2,'can_view_status') THEN RAISE EXCEPTION 'someone else''s complaint opened'; END IF;
 -- an ended link gives nothing
 UPDATE profiles SET licensee_id=NULL WHERE id=usr; INSERT INTO entity_user_access(entity_id,user_id,access_type,is_active,start_date,end_date) VALUES(e1,usr,'primary_user',true,now()-interval '9 days',now()-interval '1 day');
 IF has_portal_capability(usr,e1,'licensing','can_view_status') THEN RAISE EXCEPTION 'ended link still opens the institution'; END IF;
 RAISE NOTICE 'PASS portal rights follow the person''s own institution';

 PERFORM pg_temp.act_as(sa);
 INSERT INTO entity_supervision_assignments(entity_id,supervisor_id,supervisor_name,lead_supervisor_user_id,alternate_supervisor_user_id,regulator_id,status,effective_from,assigned_by,is_primary) VALUES(e1,lead,'lead',lead,mate,r1,'active',now()-interval '1 day',sa,true);
 INSERT INTO examinations(entity_id,title,examination_type,engagement_type,stage,domain_code,lead_examiner_id,created_by,origin_provenance) VALUES(e1,'P examination','full_scope','FULL_SCOPE_ONSITE','planned','PRUDENTIAL',lead,sa,'GOVERNED') RETURNING id INTO x;
 INSERT INTO examination_team_members(examination_id,user_id,member_name,team_role,created_by) VALUES(x,lead,'lead','lead_examiner',sa) ON CONFLICT DO NOTHING;
 INSERT INTO examination_data_requests(examination_id,item_no,title,status) VALUES(x,1,'Loan listing','draft') RETURNING id INTO q;
 IF has_permission(lead,'inspection_management','edit') THEN RAISE EXCEPTION 'the test person must hold prudential rights only'; END IF;
 IF NOT examination_action_allowed(lead,x,'edit') THEN RAISE EXCEPTION 'lead examiner cannot run the examination'; END IF;
 IF examination_action_allowed(mate,x,'edit',false) OR examination_action_allowed(far,x,'edit',false) THEN RAISE EXCEPTION 'someone outside the team or regulator can act'; END IF;
 UPDATE examinations SET domain_code='AML_CFT' WHERE id=x;
 IF examination_action_allowed(lead,x,'edit') THEN RAISE EXCEPTION 'AML/CFT examinations must keep their own rule'; END IF;
 UPDATE examinations SET domain_code='PRUDENTIAL' WHERE id=x;
 IF NOT document_source_in_scope(lead,'examination_data_request',q::text) THEN RAISE EXCEPTION 'lead cannot see the institution''s documents'; END IF;
 IF document_source_in_scope(far,'examination_data_request',q::text) THEN RAISE EXCEPTION 'another regulator sees the documents'; END IF;
 IF document_source_in_scope(far,'licensee',e1::text) OR NOT document_source_in_scope(sa,'licensee',e1::text) THEN RAISE EXCEPTION 'institution documents scope'; END IF;
 RAISE NOTICE 'PASS examination lead and document scope';

 -- The right must belong to the area the document was filed in; the regulator alone opens nothing.
 DECLARE app uuid; reg1 uuid; lic uuid; cmp uuid; aud uuid; fin uuid; nm text; BEGIN
  SELECT a.id,(application_responsibility_scope(a.id)).regulator_id INTO app,reg1 FROM applications a WHERE a.application_number='APP-2026-000004';
  lic:=pg_temp.clone_person((SELECT id FROM profiles WHERE email='officer-103@qa.olras.invalid'),reg1,'licensing'); cmp:=pg_temp.clone_person((SELECT id FROM profiles WHERE email='m1415-complaints@qa.olras.invalid'),reg1,'complaints');
  fin:=pg_temp.clone_person((SELECT id FROM profiles WHERE email='finance-109@qa.olras.invalid'),reg1,'finance'); aud:=pg_temp.clone_person((SELECT id FROM profiles WHERE email='m1415-complaints@qa.olras.invalid'),reg1,'audit');
  INSERT INTO sec_user_roles(user_id,role_id,status,assigned_by) SELECT aud,id,'active',sa FROM sec_roles WHERE name='Auditor';
  INSERT INTO file_uploads(file_name,file_path,bucket_name,entity_type,entity_id,uploaded_by,scan_status,file_size,mime_type,file_extension) VALUES('board.pdf',sa||'/form-management/application/'||app||'/board.pdf','secure-documents','application',app::text,sa,'clean',10,'application/pdf','pdf') RETURNING file_path INTO nm;
  IF NOT has_permission(cmp,'complaint_management','view') THEN RAISE EXCEPTION 'the complaints officer must hold the complaints right'; END IF;
  PERFORM pg_temp.act_as(lic); IF NOT sec_secure_document_readable(nm) THEN RAISE EXCEPTION 'licensing officer lost the application''s document'; END IF;
  PERFORM pg_temp.act_as(cmp); IF sec_secure_document_readable(nm) OR document_open_to(cmp,'application',app::text) OR user_can_access_document_object(nm) THEN RAISE EXCEPTION 'a complaints right opened an application''s document'; END IF;
  PERFORM pg_temp.act_as(fin); IF sec_secure_document_readable(nm) THEN RAISE EXCEPTION 'Finance opened an application''s document'; END IF;
  PERFORM pg_temp.act_as(aud); IF NOT sec_secure_document_readable(nm) THEN RAISE EXCEPTION 'audit access lost'; END IF;
  UPDATE profiles SET regulator_id=r2 WHERE id=aud; IF sec_secure_document_readable(nm) THEN RAISE EXCEPTION 'audit access crossed regulators'; END IF;
  IF document_staff_right(cmp,'aml_assessment',NULL) IS NOT TRUE THEN RAISE EXCEPTION 'AML/CFT documents must keep their own rule'; END IF;
  PERFORM pg_temp.act_as(sa); IF NOT sec_secure_document_readable(nm) THEN RAISE EXCEPTION 'Super Administrator lost a document'; END IF;
 END;
 RAISE NOTICE 'PASS documents need the right of their own area';
END $$;
ROLLBACK;
