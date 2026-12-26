import api
from lib import *
AS=sql("select id from fp_assessments limit 1"); IN=sql("select id from fp_individuals limit 1"); R2='8dd8ac87-4e11-4a6b-8991-bf88cb03d7c3'
H=lambda: sql("select md5(coalesce((select string_agg(x::text,'' order by id) from fp_assessments x),'')||coalesce((select string_agg(x::text,'' order by id) from fp_individuals x),'')||(select count(*) from application_fp_links)||(select count(*) from fp_determinations)||(select count(*) from fp_committees)||(select count(*) from fp_individual_roles))")
def q(l,w,fn,a): r=rpc(w,fn,a); m=(r[1].get('message') or str(r[1])) if isinstance(r[1],dict) else str(r[1]); print(f"{l:42} {str(w):26} {r[0]} {m[:150]}")
def main():
    h=H()
    for w in ("A","sup","m-readonly","fin","m-conduct","m-institution-a","h.marquis@qa.olras.invalid","fp-other",None):
        q("start a case for the application",w,"fp_assessment_initiate_for_application",{"_individual_id":IN,"_application_ref":"APP-2026-000006","_declaration_data":{},"_role_id":None,"_licensee_id":None,"_role_note":"Attempt for the refusal check"})
        q("start a stand-alone case",w,"fp_assessment_initiate",{"_individual_id":IN,"_assessment_type":"triggered","_declaration_data":{},"_role_id":None,"_licensee_id":None,"_regulator_id":None})
        q("record a decision",w,"fp_determination_record",{"_assessment_id":AS,"_individual_id":IN,"_outcome":"approved","_rationale":"Attempt for the refusal check"})
    for l,a in (("unknown application",{"_application_ref":"APP-2026-009999"}),("application already decided",{"_application_ref":"APP-2026-000004"}),("no application named",{"_application_ref":""})): q(l,"fp","fp_assessment_initiate_for_application",{"_individual_id":IN,"_declaration_data":{},"_role_id":None,"_licensee_id":None,"_role_note":None,**a})
    q("no person","fp","fp_assessment_initiate",{"_individual_id":None,"_assessment_type":"triggered","_declaration_data":{},"_role_id":None,"_licensee_id":None,"_regulator_id":None})
    q("unknown kind of case","fp","fp_assessment_initiate",{"_individual_id":IN,"_assessment_type":"whatever","_declaration_data":{},"_role_id":None,"_licensee_id":None,"_regulator_id":None})
    q("person without a name","fp","fp_individual_create",{"_payload":{"full_name":" "}}); q("same person twice","fp","fp_individual_create",{"_payload":{"full_name":"Helena Marquis","national_id":"LC7204118"}})
    q("decide while still a draft","fp","fp_determination_record",{"_assessment_id":AS,"_individual_id":IN,"_outcome":"approved","_rationale":"Attempt for the refusal check"})
    for w in("fp-other","A","fp"): print("direct change",w,rest(w,"PATCH",f"/rest/v1/fp_assessments?id=eq.{AS}",{"status":"approved"},"return=representation"))
    print("NOTHING CHANGED",h==H())
    print("-- R-03 who sees the person, case and link")
    for w in("fp","A","sup","app","comm","fin","m-readonly","m-conduct","m-supervisor","fp-other","ret","m04-supervisor-other@qa.olras.invalid","h.marquis@qa.olras.invalid","m-institution-a","admin"):
        c=[]
        for t in("fp_individuals","fp_assessments","application_fp_links"): s,b=rest(w,"GET",f"/rest/v1/{t}?select=id"); c.append(len(b) if s==200 else s)
        s,b=rpc(w,"fp_assessment_case",{"_assessment_id":AS}); s2,b2=rpc(w,"fp_find_duplicate_candidates",{"_full_name":"Helena Marquis","_date_of_birth":None,"_national_id":None,"_limit":5}); s3,b3=rpc(w,"fp_dashboard_metrics",{})
        print(f"{w:40} rows {c} case {s} {'opens' if s==200 and b else str(b)[:60]} | search {s2} {len(b2) if isinstance(b2,list) else str(b2)[:50]} | dashboard {s3} {str(b3)[:70]}")
main()
