import re,hashlib
run=open('/tmp/s16/run.sql').read()
need=['can_access_review_entity','can_read_fp_licensee','can_read_prudential_entity','entity_license_entitlements','finalize_complaint_with_attachments','prudential_visible_entities']
lines=[l for l in run.split('\n') if l.startswith('  bad := bad || pg_temp.s16f(') and any("s16f('%s'"%n in l for n in need)]
lines+=[l for l in run.split('\n') if l.startswith('  bad := bad || pg_temp.s16p(')]
assert len(lines)==14
helpers=run[run.index("  CREATE FUNCTION pg_temp.s16w"):run.index("  CREATE FUNCTION pg_temp.s16_eval")]
h1=run[run.index("  EXECUTE $h1$"):run.index("  bad := bad || pg_temp.s16f('application_draft_save'")]
s16=open('sql/v5/s16-institution-access-integrity.sql').read()
fin=re.search(r'CREATE OR REPLACE FUNCTION public\.finalize_complaint_with_attachments\(.*?\$function\$;',s16,re.S).group(0)[:-1]
A1="    OR public.has_role(v_uid, 'staff'::app_role)\n"
B1="""    OR public.is_super_admin(v_uid)
    -- DEF-E4-24: the role value "staff" never existed. Internal staff may attach files only to a
    -- complaint they investigate, captured themselves, or may edit within their complaint scope.
    OR (public.is_internal_staff(v_uid) AND (
          v_complaint.investigator_id = v_uid
          OR v_complaint.internal_created_by = v_uid
          OR public.has_scoped_permission(v_uid, 'complaint_management', 'edit', v_complaint.id,
               v_complaint.license_holder_id,
               (SELECT l.sector_id FROM public.licensees l WHERE l.id = v_complaint.license_holder_id),
               v_complaint.complainant_id)))
"""
A2="  SELECT id, regulator_id, complainant_id, licensee_id, intake_source\n"
B2="  SELECT id, regulator_id, complainant_id, licensee_id, intake_source, investigator_id, internal_created_by, license_holder_id\n"
assert fin.count(A1)==1 and fin.count(A2)==1
fin2=fin.replace(A1,B1).replace(A2,B2)
body=lambda t: re.search(r'AS \$function\$(.*)\$function\$',t,re.S).group(1)
print('E4-24 body md5',hashlib.md5(body(fin2).encode()).hexdigest(),' S16 body md5',hashlib.md5(body(fin).encode()).hexdigest())
open('sql/v7/def-e4-24-complaint-attachments.sql','w').write("""-- DEF-E4-24 (NOT APPLIED - for owner approval). Apply AFTER S16 (this text is the S16 version of the
-- routine plus the correction). The routine compared the caller with a role value "staff" that does not
-- exist. Replaced by: Super Administrator, or internal staff who investigate the complaint, captured it,
-- or may edit it within their complaint scope. The complainant, the legacy administrator role and a
-- current institution link are unchanged; file ownership, quarantine and already-linked checks are
-- unchanged. No unrestricted attachment access is introduced.

"""+fin2+";\n")
open('sql/v7/def-e4-24-complaint-attachments.rollback.sql','w').write("-- Rollback of DEF-E4-24: restores the S16 version of the routine (S16 must still be applied).\n\n"+fin+";\n")
def q(s,tag):
    assert ('$'+tag+'$') not in s; return '$'+tag+'$'+s+'$'+tag+'$'
T=open('/tmp/s16/tpl4.sql').read()
T=T.replace('@@HELPERS@@',helpers).replace('@@H1@@',h1).replace('@@LINES@@','\n'.join(lines))
T=T.replace('@@A1@@',q(A1,'a1')).replace('@@A2@@',q(A2,'a2')).replace('@@B1@@',q(B1,'b1')).replace('@@B2@@',q(B2,'b2'))
assert '@@' not in T
open('tests/s16-run4-and-def-e4-24.sql','w').write(T); print(len(T))
