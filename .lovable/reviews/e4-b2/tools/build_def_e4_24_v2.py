import re,hashlib
s16=open('sql/v5/s16-institution-access-integrity.sql').read()
fin=re.search(r'CREATE OR REPLACE FUNCTION public\.finalize_complaint_with_attachments\(.*?\$function\$;',s16,re.S).group(0)[:-1]
A1="""  ELSIF NOT (
    v_complaint.complainant_id = v_uid
    OR public.has_role(v_uid, 'admin'::app_role)
    OR public.has_role(v_uid, 'staff'::app_role)
    OR EXISTS (
      SELECT 1 FROM public.entity_user_access eua
       WHERE (eua.user_id = v_uid AND eua.entity_id = v_complaint.licensee_id) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)
    )
  ) THEN
"""
B1="""  -- DEF-E4-24 (owner conditions, 2 Dec 2026). The role value "staff" never existed, and the legacy
  -- "admin" role alone no longer opens any complaint. A signed-in caller is accepted only as:
  --   1. the complainant of this complaint;
  --   2. a Super Administrator;
  --   3. internal staff inside the complaint's regulator scope who also investigate it, captured it,
  --      or may edit it within their complaint scope;
  --   4. an institution user with a current link to an institution that has an open information
  --      request or open representation invitation on this complaint. Belonging to the institution
  --      alone is not enough.
  -- The whole test is null-safe: an undecided result refuses.
  ELSIF NOT COALESCE(
    v_complaint.complainant_id IS NOT DISTINCT FROM v_uid
    OR public.is_super_admin(v_uid)
    OR (public.is_internal_staff(v_uid)
        AND CASE
              WHEN v_complaint.regulator_id IS NOT NULL
                THEN public.sec_actor_covers_regulators(v_uid, ARRAY[v_complaint.regulator_id])
              WHEN v_complaint.license_holder_id IS NOT NULL
                THEN public.sec_actor_covers_entity(v_uid, v_complaint.license_holder_id)
              ELSE v_complaint.internal_created_by IS NOT DISTINCT FROM v_uid
            END
        AND (
          (v_complaint.investigator_id IS NOT DISTINCT FROM v_uid
             AND public.has_permission(v_uid, 'complaint_management', 'view'))
          OR (v_complaint.internal_created_by IS NOT DISTINCT FROM v_uid
             AND public.has_permission(v_uid, 'complaint_management', 'create'))
          OR public.has_scoped_permission(v_uid, 'complaint_management', 'edit', v_complaint.id,
               v_complaint.license_holder_id,
               (SELECT l.sector_id FROM public.licensees l WHERE l.id = v_complaint.license_holder_id),
               v_complaint.complainant_id)))
    OR (NOT public.is_internal_staff(v_uid) AND EXISTS (
          SELECT 1 FROM public.entity_user_access eua
           WHERE eua.user_id = v_uid
             AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)
             AND (EXISTS (SELECT 1 FROM public.complaint_rfis r
                           WHERE r.complaint_id = v_complaint.id AND r.licensee_id = eua.entity_id
                             AND r.status = 'open' AND r.dispatched_at IS NOT NULL AND r.closed_at IS NULL)
               OR EXISTS (SELECT 1 FROM public.complaint_representations cr
                           WHERE cr.complaint_id = v_complaint.id AND cr.licensee_id = eua.entity_id
                             AND cr.status = 'OPEN' AND cr.closed_at IS NULL))))
  , false) THEN
"""
A2="  SELECT id, regulator_id, complainant_id, licensee_id, intake_source\n"
B2="  SELECT id, regulator_id, complainant_id, licensee_id, intake_source, investigator_id, internal_created_by, license_holder_id\n"
assert fin.count(A1)==1 and fin.count(A2)==1
fin2=fin.replace(A1,B1).replace(A2,B2)
body=lambda t: re.search(r'AS \$function\$(.*)\$function\$',t,re.S).group(1)
md=hashlib.md5(body(fin2).encode()).hexdigest()
open('sql/v7/def-e4-24-complaint-attachments.scoped.sql','w').write("""-- DEF-E4-24 scoped correction (approved 2 Dec 2026 with conditions). Applies on top of S16.
-- Removes the unrestricted legacy administrator acceptance and the bare institution-link acceptance.
-- File ownership, quarantine, already-linked and trusted public-intake checks are unchanged.
-- Expected body fingerprint after applying: %s

"""%md+fin2+";\n")
open('sql/v7/def-e4-24-complaint-attachments.scoped.rollback.sql','w').write("-- Rollback of the DEF-E4-24 scoped correction: restores the S16 version of the routine.\n\n"+fin+";\n")
def q(s,tag):
    assert ('$'+tag+'$') not in s; return '$'+tag+'$'+s+'$'+tag+'$'
T=open('tests/def-e4-24-scoped.template.sql').read()
T=T.replace('@@A1@@',q(A1,'a1')).replace('@@A2@@',q(A2,'a2')).replace('@@B1@@',q(B1,'b1')).replace('@@B2@@',q(B2,'b2')).replace('@@MD5@@',md)
assert '@@' not in T
open('tests/def-e4-24-scoped-run.sql','w').write(T); print(md,len(T))
