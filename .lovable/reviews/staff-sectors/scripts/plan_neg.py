"""Every plan action, tried directly by people who must be refused, then the plan is unchanged. Usage: plan_neg.py <plan id>"""
import sys; sys.path.insert(0,'/tmp/ss')
import api
P=sys.argv[1]; I=api.sql(f"select id from supervisory_plan_item where plan_id='{P}' order by due_date limit 1")
R="Boundary check by another regulator."; bad=0
st=lambda:api.sql(f"select status,updated_at,(select count(*) from supervisory_plan_event where plan_id=p.id),(select count(*) from supervisory_plan_item where plan_id=p.id),(select count(*) from supervisory_plan_change where plan_id=p.id) from supervisory_plan p where id='{P}'")
b0=st()
for w in sys.argv[2:]:
    w=None if w=="signed-out" else w
    for n,a in [("supervisory_plan_decision",{"_plan_id":P,"_decision":d,"_reason":R}) for d in("approve","reject","activate","complete","cancel")]+[("supervisory_plan_lifecycle",{"_plan_id":P,"_to_status":"CANCELLED","_rationale":R}),("supervisory_plan_item_save",{"_plan_id":P,"_title":"Boundary"}),("supervisory_plan_action_create",{"_plan_id":P,"_title":"Boundary"}),("supervisory_plan_action_transition",{"_action_id":I,"_to_status":"completed"}),("supervisory_plan_activity_set_status",{"_item_id":I,"_status":"IN_PROGRESS"}),("supervisory_plan_change_request",{"_plan_id":P,"_item_id":None,"_change_type":"SCOPE","_new_scope":"Another scope for the plan","_reason":R}),("supervisory_plan_change_request",{"_plan_id":P,"_item_id":I,"_change_type":"REASSIGN","_new_owner_id":api.sql("select id from auth.users where email like 'm1415-supervisor2@%'"),"_reason":R}),("supervisory_intervention_open",{"_plan_id":P,"_intervention_type":"TARGETED_EXAMINATION","_title":"Boundary","_basis":R}),("examination_create_from_plan",{"_item_id":I,"_payload":{"lead_examiner_id":api.sql("select id from auth.users where email like 'm1415-examiner@%'")}}),("conduct_plan_transition",{"_id":P,"_to_status":"APPROVED","_rationale":R}),("conduct_plan_case",{"_id":P})]:
        s,b=api.rpc(w,n,a); m=(b.get('message') if isinstance(b,dict) else str(b)) or ""
        ok=s in(401,403,404) or (s==400 and ("not_found" in m or 'transition_not_permitted' in m))
        if not ok: bad+=1
        print("refused" if ok else "PROBLEM",w or "signed-out",n,a.get("_decision") or a.get("_change_type") or "",s,m[:90])
    print("reads:",w,{t:(lambda r:len(r[1]) if r[0]==200 else r[0])(api.rest(w,"GET",f"/rest/v1/{t}?select=*&{c}=eq.{P}")) for t,c in(("supervisory_plan","id"),("supervisory_plan_item","plan_id"),("supervisory_plan_event","plan_id"),("supervisory_plan_change","plan_id"),("supervisory_plan_schedule","plan_id"),("conduct_supervisory_plans","id"),("supervisory_plans","id"))})
print("unchanged:",b0==st(),"problems:",bad)
