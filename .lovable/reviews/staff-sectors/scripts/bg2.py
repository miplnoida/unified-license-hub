from api import *
A2=sql("select id from applications where application_number='APP-2026-000007'"); A3=sql("select id from applications where application_number='APP-2026-000003'")
def snap(): return sql("select md5(string_agg(a::text,'' order by id)) from applications a")+sql("select count(*) from approval_actions")+"/"+sql("select count(*) from audit_logs where action ilike '%remark%'")
def call(who,fn,body,label):
    b=snap(); s,r=rest(who,"POST",f"/functions/v1/{fn}",body); print(f"{fn:34} {label:34} -> {s} {json.dumps(r)[:150]} | unchanged={b==snap()}",flush=True)
who=[("A","allowed officer (Banking)"),("B","responsibility ended"),("C","Banking only, on Real Estate"),("other","another regulator"),("ro","read-only"),("fin","finance"),(None,"signed out")]
for w,l in who:
    t=A3 if w in("C","A") else A2
    call(w,"preview-decision-documents",{"application_id":t,"action_type":"approve"},l)
for w,l in who+[("app","approver")]:
    call(w,"add-application-remark",{"application_id":A3 if w in("C",) else A2,"remark":"Boundary check","comments":"Boundary check"},l)
for w,l in [("other","another regulator"),("app","approver"),(None,"signed out")]:
    call(w,"approve-pre-licensee",{"application_id":A2},l)
for w,l in [("other","another regulator"),("B","ended"),(None,"signed out")]:
    call(w,"evaluate-application-sufficiency",{"application_id":A2},l); call(w,"application-acknowledgement",{"application_id":A2},l)
    call(w,"perform-workflow-action",{"application_id":A2,"instance_id":sql(f"select id from workflow_instances where entity_id='{A2}'"),"step_id":sql(f"select current_step_id from workflow_instances where entity_id='{A2}'"),"action_type":"approve","comments":"x"},l)
