from ex import *
import ex
E=ex.setexam("exam_c"); eid=E.split("/")[-1]
F=open("finding_c.txt").read().strip(); fid=F.split("/")[-1]
exec(open("t13f.py").read().split("async def main")[0].split("E=ex.setexam")[1].split("\n",1)[1])
async def ftab(page,tab):
    await page.goto(BASE+F,wait_until="domcontentloaded")
    t=page.get_by_role("tab",name=re.compile("^"+tab)); await expect(t).to_be_visible(); await t.click()
    p=page.get_by_role("tabpanel"); await expect(p).to_be_visible(); return p
async def life(page,label,why):
    p=await ftab(page,"Closure")
    await p.get_by_role("button",name=label).click()
    d=page.get_by_role("dialog"); await expect(d).to_be_visible(); await d.locator("textarea").fill(why)
    await d.get_by_role("button",name="Record decision").click(); await tst(page)
    await expect(d).to_be_hidden()
async def main(b):
    cur=None
    try:
        _,ex1=await login(b,"ex1"); cur=ex1; _,is1=await login(b,"is1")
        T2="Final examination report - Coral Harbour Bank 2026"
        async def tryclose(page,who,want):
            p=await show(page,E,"Current step",60)
            await p.get_by_role("button",name="Complete examination").click()
            t=await tst(page,want); return t
        if "rem" in sys.argv:
            p=await show(ex1,E,"Current step",60)
            await p.get_by_role("button",name="Start remediation").click(); await tst(ex1,"Moved")
            p=await show(ex1,E,"Current step",1300)
        if "g1" in sys.argv:
            cur=is1; print("GATE 1: is1 closes while a confidential finding it cannot see is in draft"); await tryclose(is1,"is1","finding")
            cur=ex1; p=await ftab(ex1,"Closure"); print("closure panel:",(await p.inner_text()).replace("\n"," | ")[:700])
            print("   candidates offered:"); await p.locator("#finding_owner").click(); print("   ",await ex1.get_by_role("option").all_inner_texts())
            await ex1.get_by_role("option",name="Planning Supervisor One").click() if await ex1.get_by_role("option",name="Planning Supervisor One").count() else await ex1.get_by_role("option").nth(1).click()
            await p.get_by_role("button",name="Assign",exact=True).click(); await tst(ex1,"Responsible officer assigned")
            oosid=json.loads((await api(ex1,"GET","/rest/v1/profiles?select=id&email=eq.m1213-oos@qa.olras.invalid"))[1])
            print("NEG assign out-of-scope officer via API:",await api(ex1,"POST","/rest/v1/rpc/supervisory_finding_update",{"_finding_id":fid,"_patch":{"owner_id":oosid[0]["id"] if oosid else "00000000-0000-4000-8000-000000000009"},"_rationale":"Assign to an officer outside the institution"}))
            await life(ex1,"Send for review","Evidence in working paper WP-001 supports the finding; ready for supervisory review.")
            p=await ftab(ex1,"Closure"); print("ex1 options now:",[x for x in await p.get_by_role("button").all_inner_texts()])
        if "g2" in sys.argv:
            _,ps1=await login(b,"ps1"); cur=ps1
            for k,pg in [("is1",is1),("ps1 (responsible officer)",ps1)]: print(k,"reads confidential finding:",(await api(pg,"GET",f"/rest/v1/supervisory_finding?select=reference,status&id=eq.{fid}"))[1][:90])
            cur=ps1; p=await ftab(ps1,"Corrective actions")
            await p.get_by_role("button",name=re.compile("corrective action",re.I)).first.click()
            d=ps1.get_by_role("dialog"); await expect(d).to_be_visible()
            await d.locator("textarea").nth(0).fill("Reclassify the four affected loans and book the additional provisions required.")
            await d.locator("textarea").nth(1).fill("Classification and provisions agree with the prudential standard for the full past-due portfolio.")
            await d.locator("input").nth(0).fill("Chief Credit Officer"); await d.locator("input[type=date]").fill("2027-03-31")
            await d.get_by_role("button",name="Raise corrective action").click(); await expect(d).to_be_hidden()
            p=await ftab(ps1,"Corrective actions"); print("actions:",(await p.inner_text()).replace("\n"," | ")[:400])
        if "g3" in sys.argv:
            cur=is1; print("GATE 3: close with an unsent information request"); await tryclose(is1,"is1","information request")
            cur=ex1; p=await show(ex1,E,"Data requests",300)
            await p.get_by_role("button",name="Not yet sent").click() if False else None
            await p.get_by_role("button",name="Remove request").first.click(); await tst(ex1,"Removed|emoved")
            p=await show(ex1,E,"Data requests",300)
        if "close" in sys.argv:
            cur=is1; t=await tryclose(is1,"is1","Closed|closed|Moved")
            p=await show(is1,E,"Overview",900); p=await show(is1,E,"History",700)
            cur=ex1; p=await show(ex1,E,"Current step",500); p=await show(ex1,E,"Findings",600)
            print("after close, write attempts:",(await api(ex1,"POST","/rest/v1/examination_data_requests",{"examination_id":eid,"title":"Late request after closure","item_no":9}))[:2], await trans(ex1,"fieldwork"))
    except Exception:
        await fail(cur,"t13g"); raise
asyncio.run(run(main))
