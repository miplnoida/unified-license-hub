import asyncio,sys,re
sys.path.insert(0,'/tmp/browser/m1213')
from lib import *
PLAN=[("Windward Trust Bank Limited","4 - Marginal",None),("Coral Harbour Bank Limited","3 - Fair","new"),("Meridian Commercial Bank Limited","2 - Satisfactory","new")]
EXIST={"Windward Trust Bank Limited":"/prudential/assessments/68155385-337b-41b5-a437-c2cf5dc9e240"}
async def stage_action(page,url,who):
    await page.goto(BASE+url,wait_until="domcontentloaded")
    panel=page.get_by_role("tabpanel",name="Current step"); await expect(panel).to_be_visible()
    await expect(panel.get_by_role("button").first).to_be_visible()
    names=[n for n in await panel.get_by_role("button").all_inner_texts()]
    print(who,"buttons:",names, "| stage:", await panel.get_by_role("heading").first.inner_text())
    tb=panel.get_by_placeholder("Record the supervisory reasoning for this decision.")
    if await tb.count(): await tb.fill("Component ratings and rationale are supported by the accepted return figures.")
    target=[n for n in names if n not in ("Resolve",) and not re.search("return|revis|reject",n,re.I)][0]
    await panel.get_by_role("button",name=target,exact=True).click()
    await expect(panel.get_by_role("button",name=target,exact=True)).to_be_hidden(timeout=30000)
    print(who,"did:",target,"-> stage:", await panel.get_by_role("heading").first.inner_text())
async def main(b):
    urls={}
    ctx,p=await login(b,"pa1")
    try:
        for ent,rating,mode in PLAN:
            if mode=="new":
                await p.goto(BASE+"/prudential/assessments",wait_until="domcontentloaded")
                await p.get_by_role("button",name="New assessment").click()
                d=p.get_by_role("dialog")
                await pick(p,d,"Entity",ent)
                await d.get_by_role("combobox",name="Accepted return relied on").click()
                opts=p.get_by_role("option"); await expect(opts.nth(1)).to_be_visible(); print(ent,"return:",await opts.nth(1).inner_text())
                await opts.nth(1).click()
                await d.get_by_role("button",name="Create",exact=True).click()
                await expect(p).to_have_url(re.compile(r"/prudential/assessments/[0-9a-f-]{36}"),timeout=30000)
                urls[ent]=p.url.replace(BASE,"").split("?")[0]
            else:
                urls[ent]=EXIST[ent]; await p.goto(BASE+urls[ent],wait_until="domcontentloaded")
            await p.get_by_role("tab",name="Risk assessment").click()
            tp=p.get_by_role("tabpanel",name="Risk assessment")
            await expect(p.get_by_test_id("component-score")).to_be_visible()
            try:
                await expect(p.get_by_test_id("component-score")).to_contain_text("3 of 3",timeout=5000); done=True
            except AssertionError: done=False
            for i in ([] if done else range(3)):
                await tp.get_by_role("combobox").nth(i+1).click()
                await p.get_by_role("option",name=rating,exact=True).click()
                await tp.get_by_role("textbox").nth(3+i).fill("Rated from the reported figures in the accepted return and peer position.")
                await tp.get_by_role("button",name="Save component").nth(i).click()
                await expect(p.get_by_test_id("component-score")).to_contain_text(f"{i+1} of 3 components rated",timeout=20000)
            await tp.get_by_role("combobox").nth(0).click()
            await p.get_by_role("option",name=rating,exact=True).click()
            tbs=tp.get_by_role("textbox")
            await tbs.nth(0).fill("Rating reflects capital, asset quality and liquidity figures in the accepted return.")
            await tbs.nth(1).fill("Overall condition consistent with component ratings.")
            await tbs.nth(2).fill("Include in the risk-based annual supervisory plan.")
            async with p.expect_response(lambda r: "/rest/v1/" in r.url and r.request.method in ("POST","PATCH"),timeout=20000) as ri:
                await tp.get_by_role("button",name="Save assessment").click()
            r=await ri.value; print("save assessment:",r.status,r.url.split("/rest/v1/")[1][:60],(await r.text())[:200])
            print(ent,"score:",await p.get_by_test_id("component-score").inner_text())
            await stage_action(p,urls[ent],"pa1")
        print("URLS",urls)
        c1,p1=await login(b,"ps1")
        for ent,u in urls.items(): await stage_action(p1,u,"ps1")
        c2,p2=await login(b,"ps2")
        for ent,u in urls.items():
            await stage_action(p2,u,"ps2")
            await expect(p2.get_by_text("Published as risk of record")).to_be_visible(timeout=20000)
            print(ent,"published")
        await p2.screenshot(path=str(SHOTS/"s3_published.png"))
    except Exception:
        for pg in (p,):
            await fail(pg,"s3")
        try: await fail(p1,"s3b"); await fail(p2,"s3c")
        except Exception: pass
        raise
asyncio.run(run(main))
