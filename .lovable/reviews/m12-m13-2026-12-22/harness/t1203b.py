from ex import *
from t1203 import dump
U=open("thematic_url.txt").read().strip(); rid=U.split("/")[-1]
async def opn(page,tab):
    await page.goto(BASE+U,wait_until="domcontentloaded"); m=page.locator("main"); await expect(m).to_contain_text("TR-2026-")
    if tab:
        await m.get_by_role("tab",name=re.compile("^"+tab)).click()
    p=m.get_by_role("tabpanel"); await expect(p).to_be_visible(); return m,p
async def adv(page,label,note="Step complete; moving the review forward."):
    m,_=await opn(page,None)
    await m.get_by_role("button",name=re.compile("Advance → "+label)).click()
    d=page.get_by_role("dialog"); await expect(d).to_be_visible()
    if await d.locator("textarea").count(): await d.locator("textarea").fill(note)
    await d.get_by_role("button",name="Confirm").click(); return await tst(page,"Status changed|→|cannot|required|must|denied|not")
async def lab(p,label): return p.locator("div",has=p.page.get_by_text(label,exact=True)).last
async def main(b):
    cur=None
    try:
        _,ps1=await login(b,"ps1"); cur=ps1
        if "scope" in sys.argv:
            await adv(ps1,"Scoped"); await adv(ps1,"Evidence Collection")
        if "evidence" in sys.argv:
            for st,ref,notes in [("return","Prudential return 2026-Q3, Windward Trust Bank","Questionnaire Q1-Q6 answered; 25 past-due loans sampled, 7 classified late."),
                                 ("return","Prudential return 2026-Q3, Coral Harbour Bank","Questionnaire Q1-Q6 answered; 25 past-due loans sampled, 4 classified late."),
                                 ("document","Classification policy, Meridian Commercial Bank","Questionnaire Q1-Q6 answered; 25 past-due loans sampled, 0 classified late.")]:
                m,p=await opn(ps1,"Evidence")
                await p.locator("select").nth(0).select_option(st); await p.get_by_placeholder("URL, doc id").fill(ref); await p.locator("textarea").fill(notes)
                await p.get_by_role("button",name="Add evidence").click(); await tst(ps1,"Evidence recorded")
            m,p=await opn(ps1,"Evidence"); print("evidence:",(await p.inner_text()).replace("\n"," | ")[-700:])
            await adv(ps1,"Analysis")
        if "findings" in sys.argv:
            m,p=await opn(ps1,"Findings")
            print("NEG finding without title"); await p.get_by_role("button",name="Add finding").click(); await tst(ps1,"Enter a title")
            for t,sev,lic,det in [("Late classification of past-due loans (7 of 25 sampled)","high","Windward","Seven of 25 sampled loans were classified after the 90-day trigger; provisions understated."),
                                  ("Late classification of past-due loans (4 of 25 sampled)","medium","Coral Harbour","Four of 25 sampled loans were classified after the 90-day trigger."),
                                  ("Cohort result: classification timeliness worsens with the published risk rating","medium",None,"Exceptions per 25 loans: Windward (rated 4) 7, Coral Harbour (rated 3) 4, Meridian (rated 2) 0.")]:
                m,p=await opn(ps1,"Findings")
                await p.locator("input").nth(0).fill(t); await p.locator("select").nth(0).select_option(sev)
                if lic: await p.locator("select").nth(1).select_option(label=[x for x in await p.locator("select").nth(1).locator("option").all_inner_texts() if lic in x][0])
                await p.locator("textarea").nth(0).fill(det); await p.locator("textarea").nth(1).fill("Classification relies on manual month-end review rather than system arrears triggers.")
                await p.get_by_role("button",name="Add finding").click(); await tst(ps1,"Finding added")
            m,p=await opn(ps1,"Findings"); print("findings:",(await p.locator("table").inner_text()).replace("\n"," | ")[:900])
        if "issue" in sys.argv:
            for i in range(3):
                m,p=await opn(ps1,"Findings"); bt=p.get_by_role("button",name="Issue",exact=True)
                if not await bt.count(): break
                n=await bt.count(); await bt.first.click(); await expect(p.get_by_role("button",name="Issue",exact=True)).to_have_count(n-1)
            m,p=await opn(ps1,"Findings"); print("findings:",(await p.locator("table").inner_text()).replace("\n"," | ")[:600])
            await adv(ps1,"Findings Issued")
        if "actions" in sys.argv:
            m,p=await opn(ps1,"Actions")
            pass
            for t,fi,lic,due in ([("Reclassify late-classified loans and book provisions","7 of 25","Windward","2027-03-31")] if "wind" in sys.argv else []) or [("Reclassify late-classified loans and book provisions (Coral Harbour)","4 of 25","Coral Harbour","2027-03-31"),("Move classification to automatic arrears triggers","Cohort result",None,"2027-06-30")]:
                m,p=await opn(ps1,"Actions")
                await p.locator("input").nth(0).fill(t)
                sel=p.locator("select"); await sel.nth(1).select_option(label=[x for x in await sel.nth(1).locator("option").all_inner_texts() if fi in x][0])
                if lic: await sel.nth(2).select_option(label=[x for x in await sel.nth(2).locator("option").all_inner_texts() if lic in x][0])
                await p.locator("input[type=date]").fill(due); await p.locator("textarea").fill("Complete and send evidence to the supervisor by the due date.")
                await p.get_by_role("button",name="Add action").click(); await tst(ps1,"Required action added")
            m,p=await opn(ps1,"Actions"); print("actions:",(await p.locator("table").inner_text()).replace("\n"," | ")[:900])
            if "wind" not in sys.argv: await adv(ps1,"Actions Required"); await adv(ps1,"Monitoring")
        if "look" in sys.argv:
            for t in ["Monitoring","Follow-up register","Report","History","Scope"]:
                m,p=await opn(ps1,t); print(f"[{t}]",(await p.inner_text()).replace("\n"," | ")[:1500]); print("   buttons:",[x for x in await p.get_by_role("button").all_inner_texts() if x.strip()])
    except Exception:
        await fail(cur,"t1203b"); raise
if __name__=="__main__": asyncio.run(run(main))
