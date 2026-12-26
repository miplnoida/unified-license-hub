from lib import *
from api import rpc,rest,sql
A="Soufriere Credit Services Ltd"; B="Gros Islet Savings and Loans Ltd"
names={k:sql(f"select full_name from profiles p join auth.users u using(id) where u.email='{E[k]}'") for k in("m-examiner","m-supervisor","m-supervisor2","m-outofscope")}
def tmsg(b): return b.get("message") or b.get("error") or json.dumps(b)[:200] if isinstance(b,dict) else json.dumps(b)[:200]
async def step(p,U,label,reason=None):
    await p.goto(BASE+U); await expect(p.get_by_test_id("plan-activities")).to_be_visible(); bt=p.get_by_role("button",name=label,exact=True)
    if not await bt.count(): return "no button; offers "+str([x for x in await p.locator("main").get_by_role("button").all_inner_texts() if x.strip()][:12])
    await bt.click(); d=p.get_by_role("dialog"); await expect(d).to_be_visible()
    if reason: await d.locator("#plan-decision-reason, #plan-change-reason").first.fill(reason)
    await d.get_by_role("button",name="Confirm").click(); return await closing(p,d)
async def closing(p,d):
    t=p.locator("[data-sonner-toast]").last; await expect(t).to_be_visible(); s=(await t.inner_text()).replace("\n"," ")
    if await d.count():
        try: await expect(d).to_be_hidden(timeout=2500)
        except AssertionError: await d.get_by_role("button",name="Cancel").click()
    await p.reload(); return s
async def change(p,U,btn,fill,reason):
    await p.goto(BASE+U); await expect(p.get_by_test_id("plan-activities")).to_be_visible(); await p.get_by_role("button",name=btn,exact=True).click(); d=p.get_by_role("dialog"); await fill(d); await d.locator("#plan-change-reason").fill(reason); await d.get_by_role("button",name="Confirm").click(); return await closing(p,d)
async def decide(p,U,row,label,reason=""):
    await p.goto(BASE+U); await expect(p.get_by_test_id("plan-activities")).to_be_visible(); r=p.get_by_test_id("plan-changes").get_by_role("row").filter(has_text=row).filter(has_text="Waiting for approval"); b=r.get_by_role("button",name=label)
    if not await b.count(): return "no button for this person"
    await b.click(); d=p.get_by_role("dialog"); await expect(d).to_be_visible()
    if reason: await d.locator("#plan-change-reason").fill(reason)
    await d.get_by_role("button",name="Confirm").click(); return await closing(p,d)
async def main(b):
    _,pa=await login(b,"m-examiner"); 
    if "new" in sys.argv:
        await pa.goto(BASE+"/supervision/plans/new"); await expect(pa.get_by_role("checkbox",name=f"Include {A}")).to_be_visible(); print("rated, highest risk first:",[r.replace("\n"," ").replace("\t"," ")[:80] for r in await pa.locator("[data-testid^='plan-row-']").all_inner_texts()])
        await pa.get_by_role("button",name="Create annual plan").click(); al=pa.locator("main").get_by_role("alert").filter(has=pa.get_by_role("listitem")); await expect(al).to_be_visible(); print("B empty:",(await al.inner_text()).replace("\n"," / "))
        await pa.get_by_role("textbox",name="Plan year *").fill("2029"); await pa.get_by_role("textbox",name="Title *").fill("Annual supervisory plan 2029"); await pa.get_by_role("textbox",name="Start date *").fill("2029-01-01"); await pa.get_by_role("textbox",name="Target completion *").fill("2029-12-31"); await pa.locator("#ap-objective").fill("Risk-based supervision of the credit institutions portfolio for 2029, prioritised by published ratings."); await pa.locator("#ap-scope").fill("Capital adequacy, asset quality and liquidity.")
        for n in(A,B): await pa.get_by_role("checkbox",name=f"Include {n}").click()
        await pa.get_by_label(f"Planned days for {A}").fill("20"); await pa.get_by_label(f"Due date for {A}").fill("2030-02-01"); await pa.get_by_role("button",name="Create annual plan").click(); await expect(al).to_be_visible(); print("B incomplete:",(await al.inner_text()).replace("\n"," / "))
        for n,o,d,due in((A,names["m-examiner"],"20","2029-03-31"),(B,names["m-examiner"],"12","2029-06-30")):
            await pa.get_by_role("combobox",name=f"Officer for {n}").click(); print(n,"officers offered:",await pa.get_by_role("option").all_inner_texts()); await pa.get_by_role("option",name=o,exact=True).click(); await pa.get_by_label(f"Planned days for {n}").fill(d); await pa.get_by_label(f"Due date for {n}").fill(due)
        await shot(pa,"T12-01-form"); await pa.get_by_role("button",name="Create annual plan").click(); await pa.wait_for_url(re.compile(r"/supervision/plans/[0-9a-f-]{36}$")); open("/tmp/ss/plan_url","w").write(pa.url.replace(BASE,""))
    U=open("/tmp/ss/plan_url").read(); PID=U.split("/")[-1]
    _,s1=await login(b,"m-supervisor"); _,s2=await login(b,"m-supervisor2")
    if "new" in sys.argv:
        print("submit:",await step(pa,U,"Submit for review","Plan prepared from the published 2029 risk ratings and ready for review.")); print("B own approval on screen:",await step(pa,U,"Approve plan","Approving my own plan."))
        for w in("m-examiner","m-readonly","m-outofscope","m-conduct-other","other","A",None):
            
            print("B approve directly:",w,(lambda r:(r[0],tmsg(r[1])))(rpc(w,"supervisory_plan_decision",{"_plan_id":PID,"_decision":"approve","_reason":"Approval by the wrong person."})),"plan read:",len(rest(w,"GET",f"/rest/v1/supervisory_plan?select=id&id=eq.{PID}")[1]) if w else "")
        print("approve by second supervisor:",await step(s2,U,"Approve plan","Priorities follow the published ratings and resources are adequate.")); print("start:",await step(s2,U,"Start plan")); await shot(s2,"T12-01-approved")
        print("C read back by the next person:",(await s1.goto(BASE+U)) and "",end=""); await expect(s1.get_by_test_id("plan-activities")).to_be_visible(); print((await s1.get_by_test_id("plan-activities").inner_text()).replace("\n"," ")[:500])
        print("saved:",sql(f"select reference,status,(select string_agg(e||':'||coalesce(o,'')||':'||coalesce(d::text,''),'; ') from (select l.name e,p.full_name o,i.due_date d from supervisory_plan_item i left join licensees l on l.id=i.licensee_id left join profiles p on p.id=i.owner_id where i.plan_id=sp.id) x) from supervisory_plan sp where id='{PID}'") if False else sql(f"select reference||' '||status from supervisory_plan where id='{PID}'"))
    if "chg" in sys.argv:
        async def re1(d): await d.get_by_role("combobox",name="New officer").click(); await pa.get_by_role("option",name=names["m-supervisor"],exact=True).click()
        async def noop(d): pass
        print("B short reason:",await change(pa,U,"Reassign "+A,re1,"short")); print("B no officer:",await change(pa,U,"Reassign "+A,noop,"No officer chosen for this reassignment.")); print("A reassign:",await change(pa,U,"Reassign "+A,re1,"Committed to another examination in the same quarter."))
        print("B past the plan year:",await change(pa,U,"Defer "+B,lambda d:d.locator("#plan-new-due").fill("2030-03-31"),"Deferral beyond the plan year requested.")); print("A defer:",await change(pa,U,"Defer "+B,lambda d:d.locator("#plan-new-due").fill("2029-08-31"),"Institution is migrating its core system until July 2029."))
        print("A scope:",await change(s1,U,"Amend scope",lambda d:d.locator("#plan-new-scope").fill("Capital adequacy, asset quality, liquidity and credit concentration."),"The published rating points to credit concentration."))
        print("B own reassign:",await decide(pa,U,"Reassign officer","Approve change")); 
        pend={c["change_type"]:c["id"] for c in rest("m-supervisor","GET",f"/rest/v1/supervisory_plan_change?select=id,change_type&plan_id=eq.{PID}&status=eq.PENDING")[1]}; print("pending",list(pend))
        for w,t in(("m-examiner","REASSIGN"),("m-outofscope","REASSIGN"),("other","REASSIGN"),("m-readonly","REASSIGN"),(None,"REASSIGN")): print("B decide directly:",w,(lambda r:(r[0],tmsg(r[1])))(rpc(w,"supervisory_plan_change_decide",{"_change_id":pend[t],"_decision":"approve","_reason":None})))
        print("B own scope change:",await decide(s1,U,"Amend scope","Approve change")); print("A approve reassign:",await decide(s1,U,"Reassign officer","Approve change")); print("B reject without reason:",await decide(s1,U,"Defer activity","Reject change")); print("A reject defer:",await decide(s1,U,"Defer activity","Reject change","The migration does not prevent an examination in June."))
        print("A approve scope:",await decide(s2,U,"Amend scope","Approve change","Agreed.")); print("A defer again:",await change(pa,U,"Defer "+B,lambda d:d.locator("#plan-new-due").fill("2029-07-31"),"One month deferral agreed with the institution.")); print("A approve defer:",await decide(s2,U,"Defer activity","Approve change"))
        print("B outside scope request:",(lambda r:(r[0],tmsg(r[1])))(rpc("m-outofscope","supervisory_plan_change_request",{"_plan_id":PID,"_item_id":None,"_change_type":"SCOPE","_new_owner_id":None,"_new_due_date":None,"_new_scope":"Out of scope request","_reason":"Request from outside the scope."})))
        _,n=await login(b,"m-supervisor",True); await n.goto(BASE+U); await expect(n.get_by_test_id("plan-activities")).to_be_visible()
        for t in("plan-activities","plan-workload","plan-changes"): print("C",t,(await n.get_by_test_id(t).inner_text()).replace("\n"," ").replace("\t"," ")[:900])
        await shot(n,"T12-04-changes")
run(main)
