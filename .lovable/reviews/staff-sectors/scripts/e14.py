from e13 import *
X=open("/tmp/ss/exam_url").read(); EID=X.split("/")[-1]; T="Loan portfolio listing at 31 December 2028"
async def req(page,p,title,frm,fmt,due,desc):
    if not await p.locator("#dr_title").count(): await p.get_by_role("button",name="Add request").first.click()
    for k,v in(("title",title),("from",frm),("format",fmt),("due",due),("desc",desc)): await p.locator("#dr_"+k).fill(v)
    await p.get_by_role("button",name="Add request").last.click(); await tst(page,"aved")
async def main(b):
    _,x=await login(b,"m-examiner"); a=sys.argv
    if "req" in a:
        p=await show(x,X,"Current step",0); await p.get_by_role("button",name="Add request").first.click(); print("empty request: Add enabled =",await p.get_by_role("button",name="Add request").last.is_enabled())
        await req(x,p,T,"Chief Credit Officer","Excel or PDF","2029-01-22","Full loan listing with classification, days past due, collateral value and provisions held.")
        p=await show(x,X,"Current step",0); await req(x,p,"Credit committee minutes for 2028","Company Secretary","PDF","2029-01-26","Signed minutes of every credit committee meeting held in 2028.")
        p=await show(x,X,"Current step",0); await p.locator("div.rounded-md.border.p-3").filter(has_text=T).get_by_role("button",name="Send request").click(); await tst(x,"issued")
        await show(x,X,"Current step",1300); await shot(x,"T13-02-A-requests")
    if "resp" in a:
        _,i=await login(b,"m-institution-a"); await i.goto(BASE+"/entity/examination-requests"); await settle(i); print("institution:",(await i.locator("main").inner_text()).replace("\n"," | ")[:800])
        c=i.locator("[data-testid^='exam-request-']").first; await c.get_by_role("button",name="Respond").click(); await c.locator("textarea").fill("short"); await c.get_by_role("button",name="Send response").click(); print("short response:",await c.get_by_role("alert").inner_text())
        await c.locator("textarea").fill("The loan portfolio listing at 31 December 2028 is attached."); await c.locator("input[type=file]").set_input_files("/tmp/ss/bank-transfer-receipt.pdf"); await expect(c.get_by_text("bank-transfer-receipt.pdf")).to_be_visible(); await c.get_by_role("button",name="Send response").click(); await tst(i,"Response sent"); await shot(i,"T13-02-A-institution")
        _,j=await login(b,"m-institution-b"); await j.goto(BASE+"/entity/examination-requests"); await settle(j); print("other institution:",(await j.locator("main").inner_text()).replace("\n"," | ")[:300])
        p=await show(x,X,"Data requests",900); d=p.get_by_test_id("response-documents"); print("lead sees response document:",await d.count(), (await d.first.inner_text()) if await d.count() else "")
        c=p.locator("div.rounded-md.border.p-3").filter(has_text=T); await c.get_by_role("button",name=re.compile("Record|response",re.I)).first.click(); await c.get_by_role("button",name="Fully received").click(); await tst(x,"recorded")
    if "field" in a:
        p=await show(x,X,"Current step",0); await p.get_by_role("button",name="Start fieldwork").click(); await tst(x)
        p=await show(x,X,"Workpapers",0); await p.get_by_role("button",name="Add workpaper").first.click()
        for k,v in(("area","Loan classification and provisioning"),("obj","Confirm that non-performing loans are classified and provisioned in line with the prudential standard."),("pop","Loans more than 90 days past due at 31 December 2028"),("popn","140"),("method","Risk-based judgemental"),("samp","25"),("exc","4"),("mexc","2"),("proc","Re-performed classification for 25 sampled loans against arrears records and collateral valuations."),("analysis","Four loans were classified one grade better than their arrears status supports; two are material."),("conc","Classification controls are partially effective; provisions are understated for the exceptions.")): await p.locator("#wp_"+k).fill(v)
        await p.get_by_role("button",name="Add workpaper").last.click(); await tst(x)
        for n in("Submit for review","Sign off as preparer"):
            p=await show(x,X,"Workpapers",0); q=p.get_by_role("button",name=n)
            if await q.count(): await q.first.click(); print(n); await tst(x)
        p=await show(x,X,"Workpapers",700); q=p.get_by_role("button",name="Sign off as reviewer")
        if await q.count(): print("lead reviews own workpaper:"); await q.first.click(); await tst(x)
        _,s=await login(b,"m-supervisor"); p=await show(s,X,"Workpapers",0); await p.get_by_role("button",name="Sign off as reviewer").first.click(); await tst(s); await show(s,X,"Workpapers",800); await shot(s,"T13-02-A-workpaper-reviewed")
    if "find" in a:
        p=await show(x,X,"Workpapers",0); await p.get_by_role("button",name="Raise finding").first.click(); d=x.get_by_role("dialog"); await expect(d).to_be_visible()
        await d.locator("#fnd_title").fill("Non-performing loans classified better than arrears status supports"); await d.locator("#fnd_cat").fill("ASSET_CLASSIFICATION")
        await d.locator("#fnd_obs").fill("Four of 25 sampled loans over 90 days past due were classified one grade better than required; provisions are understated."); await d.locator("#fnd_crit").fill("Prudential Standard on Asset Classification and Provisioning, paragraph 12"); await d.locator("#fnd_due").fill("2029-03-31"); await d.locator("#fnd_action").fill("Reclassify the affected loans, raise the additional provisions and re-perform classification for the full past-due portfolio.")
        await d.get_by_role("button",name=re.compile("Raise|Create")).last.click(); await expect(x).to_have_url(re.compile("/supervision/findings/")); open("/tmp/ss/finding_url","w").write(x.url.replace(BASE,"")); await settle(x); print("finding",x.url,(await x.locator("main").inner_text()).replace("\n"," | ")[:900]); await shot(x,"S20-finding")
run(main)
