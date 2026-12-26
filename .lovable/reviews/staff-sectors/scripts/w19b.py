from w19 import *
async def main(b):
    _,s=await login(b,"m-supervisor"); _,x=await login(b,"m-examiner")
    F="SF-PRU-2026-00001"; PI="SP-2026-00010-fca09642"
    row=lambda p,t:p.locator("tbody tr").filter(has_text=t)
    if "back" in sys.argv: await mw(s,"All work"); print("back:",await assign(s,row(s,F),"Tessa Polius","Tessa keeps the issuance decision."))
    if "go" in sys.argv:
        await mw(s,"Unassigned"); c=await row(s,F).count(); print("claim:",await assign(s,row(s,F),None,None,True) if c else "already taken in the previous run"); await mw(s); print("supervisor now owns:",[r[:190] for r in await rows(s,F)]); await shot(s,"T19-01-claimed")
        print("delegate:",await assign(s,row(s,F),"Tessa Polius","Tessa will take the issuance decision while I am on leave.")); await mw(s); print("left supervisor's list:",await rows(s,F)); await mw(s,"All work"); print("all work:",[r[:200] for r in await rows(s,F)])
        await mw(x); print("officer passes own item:",await assign(x,row(x,PI),"Tessa Polius","Passing the offsite review to Tessa for the second half.")); await mw(s,"All work"); print("reassign by supervisor:",await assign(s,row(s,PI),"Marcia Joseph","Returned to Marcia as the plan names her.")); await shot(s,"T19-01-reassigned")
    _,t=await login(b,"m-supervisor2",True); await mw(t); print("next person after sign-in:",[r[:200] for r in await rows(t,F)]); await t.reload(); await settle(t); print("after reload:",[r[:200] for r in await rows(t,F)]); await shot(t,"T19-01-C-next-person")
    await row(t,F).get_by_role("link",name="Open item").click(); await settle(t); print("opens:",t.url.replace(BASE,""),(await t.locator("main").inner_text()).replace("\n"," | ")[:160])
    for q in(PI,"EXM-2026-00002-DR2","APP-2026-000002"):
        w=s if q!="APP-2026-000002" else (await login(b,"A"))[1]
        await mw(w,"All work"); await row(w,q).get_by_role("link",name="Open item").click(); await settle(w); print(q,"opens:",w.url.replace(BASE,""),(await w.locator("main").inner_text()).replace("\n"," | ")[:150])
    # opening supervisory work a plain officer cannot see
    _,o=await login(b,"m-outofscope"); await mw(o,"All work"); print("other regulator sees:",[r[:90] for r in await rows(o)]); _,r=await login(b,"m-readonly"); await mw(r,"All work"); print("read only: assign buttons",await r.get_by_role("button",name="Assign item").count())
    U=lambda e:sql(f"select id from auth.users where email='{E[e]}'"); FK=sql("select 'FINDING_ISSUANCE:'||id from supervisory_finding where reference='SF-PRU-2026-00001'"); PK="PLAN_ITEM_DELIVERY:"+sql(f"select id from supervisory_plan_item where id::text like 'fca09642%'"); XK="EXAMINATION_STAGE_DECISION:"+open('/tmp/ss/exam_url').read().split('/')[-1]; AK="APPLICATION_ASSESSMENT:"+sql("select id from applications where application_number='APP-2026-000002'")
    st=lambda: sql("select md5(string_agg(a::text,'' order by work_key)) from supervisory_work_assignment a"); S0=st()
    def q(l,w,k,to=None,note="Reason for the change",team=None): r=rpc(w,"supervisory_work_item_assign",{"_work_key":k,"_assigned_to":to,"_assigned_team":team,"_note":note}); print(f"{l:52} {str(w):16} {r[0]} {(r[1].get('message') or str(r[1]))[:120]}")
    for k,n in((FK,"finding"),(PK,"plan item"),(XK,"examination"),(AK,"application")): q(f"{n} to another regulator's officer","m-supervisor" if n!="application" else "A",k,U("m-outofscope")); q(f"{n} to an institution user","m-supervisor" if n!="application" else "A",k,U("m-institution-a"))
    q("application to an officer of another regulator","A",AK,U("other")); q("no note","m-supervisor",FK,U("m-examiner"),""); q("no one chosen","m-supervisor",FK); q("unknown item","m-supervisor","FINDING_ISSUANCE:"+"0"*8+"-0000-4000-8000-"+"0"*12,U("m-examiner")); q("inactive team","m-supervisor",FK,None,"Reason for it","00000000-0000-4000-8000-000000009999")
    for w in("m-outofscope","m-readonly","ro","m-institution-a","fin","m-enforcement",None): q("take the finding",w,FK,U(w) if w else U("A")); 
    print("internal writer directly",rpc("m-supervisor","supervisory_work_item_assign_apply",{"_work_key":FK,"_assigned_to":U("m-examiner"),"_assigned_team":None,"_note":"direct"})[0:2]); print("direct table write",rest("m-supervisor","PATCH","/rest/v1/supervisory_work_assignment?work_key=eq."+FK,{"note":"x"})[0:2])
    print("NOTHING CHANGED:",S0==st())
run(main)
