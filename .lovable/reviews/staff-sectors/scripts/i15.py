from e13 import *
ENT='00000000-0000-4000-8000-0000000014b1'; C="41ca6d8e-ba24-439b-964c-6e42d695a214"
U=lambda e:sql(f"select id from auth.users where email='{E[e]}'")
def go(I):
    st=lambda: sql(f"select md5((select i::text from conduct_investigations i where id='{I}')||(select count(*) from conduct_investigations)||(select count(*) from complaint_investigation_tasks)||(select c::text from complaints c where id='{C}'))"); S=st()
    def q(l,w,fn,a): r=rpc(w,fn,a); m=(r[1].get('message') or r[1].get('error') or str(r[1])) if isinstance(r[1],dict) else str(r[1]); print(f"{l:44} {str(w):16} {r[0]} {m[:140]}")
    for w in("m-conduct-other","other","m-readonly","ro","A","m-institution-a","m-institution-b","m-complaints","m-conduct",None):
        q("open an investigation",w,"conduct_investigation_open",{"_payload":{"licensee_id":ENT,"priority":"medium","severity":"medium","allegation":"Attempt for the refusal check"}})
        if w!="m-conduct": q("assign the investigator",w,"conduct_investigation_step",{"_investigation_id":I,"_action_code":"ASSIGN_OWNER","_payload":{"assigned_investigator":U("m-conduct"),"assigned_to":U("m-conduct")}})
        q("change the investigation",w,"conduct_investigation_update",{"_investigation_id":I,"_patch":{"scope":"Changed"},"_justification":"Attempt for the refusal check"}) if w!="m-conduct" else None
    for l,a in(("no issue described",{"licensee_id":ENT,"priority":"medium","severity":"medium","allegation":"x"}),("investigator of another regulator",{"licensee_id":ENT,"priority":"medium","severity":"medium","allegation":"Attempt for the refusal check","assigned_investigator":U("m-conduct-other")}),("institution user as investigator",{"licensee_id":ENT,"priority":"medium","severity":"medium","allegation":"Attempt for the refusal check","assigned_investigator":U("m-institution-a")}),("institution of another regulator",{"licensee_id":'00000000-0000-4000-8000-0000000014b3',"priority":"medium","severity":"medium","allegation":"Attempt for the refusal check"})): q(l,"m-conduct-sup","conduct_investigation_open",{"_payload":a})
    q("skip to proposed outcome","m-conduct-sup","conduct_investigation_step",{"_investigation_id":I,"_action_code":"PROPOSE_OUTCOME","_payload":{"outcome":"Attempt for the refusal check only"}})
    # complaint isolation and tasks
    for w in("m-conduct-other","other","m-outofscope","m-readonly","ro","A","m-institution-a","m-institution-b","fin",None):
        r=rest(w,"GET",f"/rest/v1/complaints?id=eq.{C}&select=complaint_number"); t=rest(w,"GET",f"/rest/v1/complaint_investigation_tasks?complaint_id=eq.{C}&select=title"); print("read complaint / tasks",w,r[0],r[1] if r[0]!=200 else len(r[1]),t[0],len(t[1]) if t[0]==200 else '')
        q("add a task",w,"complaint_task_create",{"_complaint_id":C,"_title":"Attempt for the refusal check"})
    T=sql(f"select id from complaint_investigation_tasks where complaint_id='{C}' limit 1")
    for w in("m-conduct-other","m-readonly","A","m-institution-a",None): q("finish a task",w,"complaint_task_set_status",{"_task_id":T,"_status":"COMPLETED"})
    q("task to another regulator's officer","m-complaints","complaint_task_create",{"_complaint_id":C,"_title":"Attempt for the refusal check","_owner_id":U("m-conduct-other")}); q("task to an institution user","m-complaints","complaint_task_create",{"_complaint_id":C,"_title":"Attempt for the refusal check","_owner_id":U("m-institution-a")}); q("task without a description","m-complaints","complaint_task_create",{"_complaint_id":C,"_title":" "})
    print("NOTHING CHANGED",S==st())
async def main(b):
    if "open" in sys.argv:
        _,s=await login(b,"m-conduct-sup"); await s.goto(BASE+"/conduct/investigations"); await settle(s); await s.get_by_role("button",name="Open investigation").click(); d=s.get_by_role("dialog"); await d.get_by_role("button",name="Open investigation").click(); await s.wait_for_timeout(700); print("empty:",await toasts(s),await d.count())
        await d.get_by_role("combobox",name="Entity").click(); print("entities offered:",await s.get_by_role("option").all_inner_texts()); await s.get_by_role("option",name=re.compile("Soufriere")).click()
        await d.get_by_role("textbox").first.fill("Loan charges taken twice from customers in November 2026"); await d.get_by_role("textbox").last.fill("2027-03-31"); await d.get_by_role("button",name="Open investigation").click(); await s.wait_for_timeout(2000); print(await toasts(s),s.url)
    I=sql("select id from conduct_investigations order by created_at desc limit 1"); open("/tmp/ss/inv","w").write(I); go(I)
run(main)
