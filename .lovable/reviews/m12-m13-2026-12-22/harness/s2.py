import asyncio,sys,re
sys.path.insert(0,'/tmp/browser/m1213')
from lib import *
async def main(b):
    ctx2,p2=await login(b,"pa1")
    try:
        await p2.goto(BASE+"/prudential/assessments",wait_until="domcontentloaded")
        await p2.get_by_role("button",name="New assessment").click()
        d=p2.get_by_role("dialog")
        await pick(p2,d,"Entity","Windward Trust Bank Limited")
        await d.get_by_role("combobox",name="Accepted return relied on").click()
        opts=p2.get_by_role("option"); await expect(opts.nth(1)).to_be_visible(); print("returns:",await opts.all_inner_texts())
        await opts.nth(1).click()
        await d.get_by_role("button",name="Create",exact=True).click()
        await expect(p2).to_have_url(re.compile(r"/prudential/assessments/[0-9a-f-]{36}"),timeout=30000)
        print("ASSESSMENT",p2.url)
        await expect(p2.get_by_role("tab",name="Risk assessment")).to_be_visible()
        print((await p2.locator("main").aria_snapshot())[:3500])
        await p2.get_by_role("tab",name="Risk assessment").click()
        await expect(p2.get_by_test_id("component-score")).to_be_visible()
        print((await p2.locator("main").aria_snapshot())[:6000])
    except Exception:
        await fail(p2,"s2"); raise
asyncio.run(run(main))
