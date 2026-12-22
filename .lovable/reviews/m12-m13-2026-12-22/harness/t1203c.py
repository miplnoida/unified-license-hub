from ex import *
from t1203b import opn,U,rid
async def panel(page,tab,n=900):
    m,p=await opn(page,tab); print(f"[{tab}]",(await p.inner_text()).replace("\n"," | ")[:n]); print("   buttons:",[x for x in await p.get_by_role("button").all_inner_texts() if x.strip()]); return p
async def verify(page,title,outcome,ev,notes,want):
    m,p=await opn(page,"Follow-up register")
    await p.locator("tr",has_text=title).get_by_role("button",name="Verify").click()
    d=page.get_by_role("dialog"); await expect(d).to_be_visible()
    await d.locator("select").select_option(outcome); await d.locator("input").fill(ev); await d.locator("textarea").fill(notes)
    bt=d.get_by_role("button").filter(has_not_text=re.compile("Cancel|Close")).last
    if await bt.is_disabled(): print("   save disabled with notes:",repr(notes)); await d.get_by_role("button",name="Cancel").click(); return
    await bt.click(); await tst(page,want)
async def main(b):
    cur=None
    try:
        _,ps1=await login(b,"ps1"); cur=ps1; _,ps2=await login(b,"ps2")
        if "report" in sys.argv:
            m,p=await opn(ps1,"Report")
            print("NEG closure before a report is published"); 
            await p.locator("textarea").nth(6).fill("Review complete; all three banks assessed and compared.") if False else None
            await p.get_by_placeholder("Thematic review report").fill("Thematic review report - loan classification and provisioning practices 2026")
            await p.get_by_role("button",name="Prefill from findings & actions").click()
            await p.get_by_role("button",name="Save draft").click(); await tst(ps1,"Report draft saved")
            p=await panel(ps1,"Report",1300)
        if "approve" in sys.argv:
            m,p=await opn(ps1,"Report")
            await p.get_by_role("button",name=re.compile("Submit for approval|Submit report",re.I)).click(); await tst(ps1,"Submitted for approval")
            p=await panel(ps1,"Report",500)
            bt=p.get_by_role("button",name=re.compile("^Approve"))
            if await bt.count(): print("ps1 approves own report (expect refusal)"); await bt.first.click(); await tst(ps1)
            cur=ps2; p=await panel(ps2,"Report",300)
            await p.get_by_role("button",name=re.compile("^Approve")).first.click(); await tst(ps2,"Report approved")
            p=await panel(ps2,"Report",300)
            await p.get_by_role("button",name=re.compile("Publish")).first.click(); await tst(ps2)
            p=await panel(ps2,"Report",1500)
        if "v2" in sys.argv:
            m,p=await opn(ps1,"Report"); await expect(p.get_by_text("PUBLISHED REPORT")).to_be_visible()
            await p.get_by_role("button",name="New version").click()
            await p.get_by_placeholder("Thematic review report").fill("Thematic review report - version 2 with cohort table")
            await p.get_by_role("button",name="Prefill from findings & actions").click()
            await p.get_by_role("button",name="Save draft").click(); await tst(ps1,"Report draft saved")
            await p.get_by_role("button",name=re.compile("Submit for approval|Submit report",re.I)).click(); await tst(ps1,"Submitted for approval")
            reps=json.loads((await api(ps1,"GET",f"/rest/v1/thematic_review_reports?select=id,version,status&review_id=eq.{rid}&order=version"))[1]); print("reports:",reps)
            v2=[r for r in reps if r["status"]=="in_review"][0]["id"]
            print("NEG ps1 approves the report it prepared:",await api(ps1,"POST","/rest/v1/rpc/thematic_report_approve",{"_report_id":v2}))
            bt=p.get_by_role("button",name=re.compile("^Approve"))
            if await bt.count(): await bt.first.click(); await tst(ps1,"someone other|Not authorised")
            cur=ps2; m,p=await opn(ps2,"Report"); await expect(p.get_by_role("button",name=re.compile("^Reject"))).to_be_visible()
            await p.get_by_role("button",name=re.compile("^Reject")).first.click()
            d=ps2.get_by_role("dialog"); await d.locator("textarea").fill("Version 1 is already published; a second version is not needed.")
            await d.get_by_role("button").filter(has_not_text=re.compile("Cancel|Close")).last.click(); await tst(ps2)
        if "follow" in sys.argv:
            cur=ps1
            await verify(ps1,"automatic arrears triggers","verified","","short","")
            await verify(ps1,"automatic arrears triggers","verified","Board paper BP-2027-04","Arrears triggers switched on in the core banking system for all three banks' classification runs.","erif")
            await verify(ps1,"(Coral Harbour)","verified","Reclassification schedule dated 2027-01-28","Four loans reclassified and provisions booked; agreed to the general ledger.","erif")
            m,p=await opn(ps1,"Follow-up register")
            row=p.locator("tr",has_text="Windward Trust Bank"); await row.get_by_role("button",name="Extend").click()
            d=ps1.get_by_role("dialog"); await d.locator("input[type=date]").fill("2027-04-30"); await d.locator("textarea").fill("Bank requested one more month to obtain updated collateral valuations.")
            await d.get_by_role("button").filter(has_not_text=re.compile("Cancel|Close")).last.click(); await tst(ps1)
            p=await panel(ps1,"Follow-up register",900)
        if "closeneg" in sys.argv:
            cur=ps1; m,p=await opn(ps1,"Report"); await expect(p.get_by_text("Supervisory letters (3)")).to_be_visible()
            sb=p.get_by_role("button",name="Submit for closure approval")
            await p.locator("textarea").nth(-5).fill("Too short"); print("NEG short closure summary: submit disabled =",await sb.is_disabled())
            await p.locator("textarea").nth(-5).fill("Cohort of three banks assessed; classification timeliness worsens with the published rating; actions tracked in the register.")
            print("NEG one action unverified: submit disabled =",await sb.is_disabled(),"|",(await p.get_by_text(re.compile("not verified")).first.inner_text()))
            print("NEG API short summary:",await api(ps1,"POST","/rest/v1/rpc/thematic_review_request_closure",{"_review_id":rid,"_closure_summary":"Too short"}))
            print("NEG API unverified action:",await api(ps1,"POST","/rest/v1/rpc/thematic_review_request_closure",{"_review_id":rid,"_closure_summary":"Cohort of three banks assessed and compared; actions tracked."}))
            print("Screen offers no direct close:",(await ps1.locator("main").get_by_text("Closure requires report publication").count())>0)
            print("NEG API close by status change:",await api(ps1,"POST","/rest/v1/rpc/thematic_review_set_status",{"_review_id":rid,"_status":"closed","_reason":"Closing directly without approval."}))
        if "close" in sys.argv:
            cur=ps1
            await verify(ps1,"Windward Trust Bank","verified","Reclassification schedule dated 2027-02-10","Seven loans reclassified and provisions booked; agreed to the general ledger.","erif")
            m,p=await opn(ps1,"Report"); await expect(p.get_by_text("Supervisory letters (3)")).to_be_visible()
            await p.locator("textarea").nth(-5).fill("Cohort of three banks assessed; classification timeliness worsens with the published rating; all required actions verified.")
            await p.locator("textarea").nth(-4).fill("Common questionnaire and equal sample size made the three results directly comparable.")
            await p.locator("textarea").nth(-3).fill("Manual month-end classification is a sector-wide weakness.")
            await p.get_by_role("button",name="Submit for closure approval").click(); await tst(ps1)
            p=await panel(ps1,"Report",400)
            print("NEG ps1 approves own closure request (API):",await api(ps1,"POST","/rest/v1/rpc/thematic_review_approve_closure",{"_review_id":rid,"_note":"Approving my own closure request."}))
            cur=ps2; m,p=await opn(ps2,"Report"); bt=p.get_by_role("button",name=re.compile("Approve closure|^Approve")); await expect(bt.first).to_be_visible()
            await bt.first.click(); await tst(ps2)
            await ps2.goto(BASE+U,wait_until="domcontentloaded"); await expect(ps2.locator("main")).to_contain_text("Closed"); print("ps2 header:",(await ps2.locator("main").inner_text()).replace("\n"," | ")[:900])
    except Exception:
        await fail(cur,"t1203c"); raise
if __name__=="__main__": asyncio.run(run(main))
