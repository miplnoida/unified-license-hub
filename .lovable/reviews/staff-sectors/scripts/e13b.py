from e13 import *
X=open("/tmp/ss/exam_url").read(); EID=X.split("/")[-1]
async def add(page,p,name,role,days=None,conflict=None):
    await p.get_by_role("button",name="Add team member").first.click()
    await p.locator("#member_user").click(); print("  staff offered:",await page.get_by_role("option").all_inner_texts()); await page.get_by_role("option",name=name,exact=True).click()
    await p.locator("#team_role").click(); await page.get_by_role("option",name=role,exact=True).click()
    if days or conflict:
        if not await p.locator("#allocated_days").is_visible(): await p.get_by_role("button",name=re.compile("More|Optional|details",re.I)).first.click()
        if days: await p.locator("#allocated_days").fill(days)
        if conflict: await p.locator("#conflict").click(); await p.get_by_placeholder("Conflict details").fill(conflict)
    await p.get_by_role("button",name=re.compile("^(Add|Save)( to team| member)?$")).last.click(); return await tst(page)
async def req(page,p,title,frm,fmt,due,desc):
    await p.get_by_role("button",name="Add request").first.click()
    for k,v in(("title",title),("from",frm),("format",fmt),("due",due),("desc",desc)): await p.locator("#dr_"+k).fill(v)
    await p.get_by_role("button",name="Add request").last.click(); await tst(page,"aved")
async def main(b):
    _,x=await login(b,"m-examiner"); a=sys.argv
    if "team" in a:
        p=await show(x,X,"Team",0); print("reviewer with a conflict:"); await add(x,p,"Leon Augustin","Reviewer",None,"Former employee of the institution until 2024.")
        p=await show(x,X,"Team",0); print("reviewer:"); await add(x,p,"Leon Augustin","Reviewer","4")
        p=await show(x,X,"Team",0); print("examiner with declared conflict:"); await add(x,p,"Tessa Polius","Examiner","8","Close relative works in the institution's treasury department.")
        await show(x,X,"Team",900); await shot(x,"T13-02-A-team")
        p=await show(x,X,"Current step",0); await p.get_by_role("button",name="Start scoping").click(); await tst(x)
    if "scope" in a:
        p=await show(x,X,"Current step",900)
        await p.locator("#objectives").fill("Assess asset quality and credit risk management following the published rating.")
        await p.locator("#legal_basis").fill("Credit Institutions Act, section 24 (on-site examination powers)")
        for v in("Credit risk","Asset quality"): await p.locator("#risk_areas").fill(v); await p.locator("#risk_areas").press("Enter")
        await p.locator("#exclusions").fill("Market conduct and AML/CFT are outside this examination."); await p.locator("#methodology").fill("Loan file sampling, provisioning review and interviews with the credit committee."); await p.locator("#budget_days").fill("12")
        await p.get_by_role("button",name="Save",exact=True).click(); await tst(x,"saved")
        print("lead approves own scope:"); await p.get_by_role("button",name="Approve scope").click(); await tst(x,"did not prepare")
        _,s=await login(b,"m-supervisor"); p=await show(s,X,"Current step",0); await p.get_by_role("button",name="Approve scope").click(); await tst(s,"saved")
        p=await show(x,X,"Current step",0); await p.get_by_role("button",name="Finish scoping and continue").click(); await tst(x,"Moved")
    if "req" in a:
        p=await show(x,X,"Current step",0)
        await p.get_by_role("button",name="Add request").first.click(); await p.get_by_role("button",name="Add request").last.click(); await x.wait_for_timeout(900); print("empty request:",await toasts(x),[t for t in await p.locator("[role=alert],.text-destructive").all_inner_texts()][:4])
        await x.reload(); p=await show(x,X,"Current step",0)
        await req(x,p,"Loan portfolio listing at 31 December 2028","Chief Credit Officer","Excel or PDF","2029-01-22","Full loan listing with classification, days past due, collateral value and provisions held.")
        p=await show(x,X,"Current step",0); await req(x,p,"Credit committee minutes for 2028","Company Secretary","PDF","2029-01-26","Signed minutes of every credit committee meeting held in 2028.")
        p=await show(x,X,"Current step",0); await p.locator("div.rounded-md.border.p-3").filter(has_text="Loan portfolio listing").get_by_role("button",name="Send request").click(); await tst(x,"issued")
        await show(x,X,"Current step",1500); await shot(x,"T13-02-A-requests")
run(main)
