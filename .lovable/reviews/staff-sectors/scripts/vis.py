"""Rows each practice account can read, before and after the institution change."""
import sys,json; sys.path.insert(0,'/tmp/ss')
import api
from lib import E
T="licensees licenses entity_licenses entity_identifiers license_actions license_certificates license_conditions license_renewals license_terms license_decisions license_lifecycle_matters license_fee_assessments license_variations license_verification_cases licensee_products organizations parties persons entity_appointments entity_change_sets entity_user_memberships entity_user_access_requests entity_supervision_assignments applications payments supervisory_assessment supervisory_plans examinations enforcement_actions complaints returns_filed".split()
out={}
for w in E:
    if w in("draft-officer-two",): continue
    row={}
    for t in T:
        c,b=api.rest(w,"GET",f"/rest/v1/{t}?select=*&limit=1000")
        row[t]=sorted(json.dumps(x,sort_keys=True) for x in b) if c==200 else f"{c}"
    out[w]=row
json.dump(out,open(sys.argv[1],"w"))
print({w:{t:(len(v) if isinstance(v,list) else v) for t,v in r.items() if v!=[]} for w,r in out.items() if w in("A","other","ro","fin","app","m-readonly","m-examiner")})
