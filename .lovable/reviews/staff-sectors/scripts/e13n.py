from api import *
X=open("/tmp/ss/exam_url").read().split("/")[-1]
q=lambda c:sql(c)
st=lambda: q(f"select md5(string_agg(t::text,'' order by id)) from (select e::text t,id from examinations e where id='{X}' union all select m::text,id from examination_team_members m where examination_id='{X}' union all select s::text,id from examination_scoping s where examination_id='{X}' union all select d::text,id from examination_data_requests d where examination_id='{X}') z")
S=st(); U=lambda e:q(f"select id from auth.users where email='{lib.E[e]}'")
mem=q(f"select id from examination_team_members where examination_id='{X}' and team_role='examiner'"); dr=q(f"select id from examination_data_requests where examination_id='{X}' and status<>'draft' limit 1")
def p(l,w,r): print(f"{l:58} {str(w):16} {r[0]} {str(r[1])[:150]}",flush=True)
for w in ("m-outofscope","A","B","ro","m-readonly","fin","m-institution-a","m-institution-b","m-enforcement",None):
    p("add a team member",w,rpc(w,"examination_team_member_add",{"_examination_id":X,"_user_id":U("m-outofscope"),"_team_role":"examiner"}))
    p("move the examination on",w,rpc(w,"examination_transition_stage",{"_examination_id":X,"_to_stage":"fieldwork"}))
    p("end a team member",w,rpc(w,"examination_team_member_end",{"_member_id":mem}))
    p("write the scope directly",w,rest(w,"PATCH",f"/rest/v1/examination_scoping?examination_id=eq.{X}",{"objectives":"x"},"return=representation"))
    p("add a request directly",w,rest(w,"POST","/rest/v1/examination_data_requests",{"examination_id":X,"title":"Direct request","requested_from":"x"}))
    if w and "institution" not in w: p("read the examination",w,rest(w,"GET",f"/rest/v1/examinations?id=eq.{X}&select=reference"))
for l,a in(("same person twice",{"_user_id":U("m-supervisor"),"_team_role":"examiner"}),("second lead",{"_user_id":U("m-supervisor2"),"_team_role":"lead_examiner"}),("unknown role",{"_user_id":U("A"),"_team_role":"chief"}),("institution user on the team",{"_user_id":U("m-institution-a"),"_team_role":"examiner"}),("other regulator's officer on the team",{"_user_id":U("m-outofscope"),"_team_role":"examiner"})):
    p(l,"m-examiner",rpc("m-examiner","examination_team_member_add",{"_examination_id":X,**a}))
p("skip a stage","m-examiner",rpc("m-examiner","examination_transition_stage",{"_examination_id":X,"_to_stage":"final_report"}))
p("other institution answers the request","m-institution-b",rpc("m-institution-b","examination_data_request_respond",{"_request_id":dr,"_response":"Response from another institution.","_document_ids":[]}))
print("NOTHING CHANGED:",S==st())
