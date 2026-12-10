from lib import *
import re
APP="4411fd39-0086-49c1-957c-07e9cf160364"
async def main(b):
    ctx,page=await login(b, "regA", fresh=True); page.set_default_timeout(15000)
    m=page.locator("main")
    await page.wait_for_timeout(3000)
    print("landed:", page.url.replace(BASE,""))
    nav=[x.strip() for x in await page.locator("nav a, aside a").all_inner_texts() if x.strip()]; print("MENU:", nav[:30])
    await page.screenshot(path="shots/k7_applicant_home_after_licence.png")
    for p in ["/applications", f"/applications/{APP}", "/licenses"]:
        await page.goto(BASE+p, wait_until="domcontentloaded"); await page.wait_for_timeout(4000)
        t=" ".join((await m.inner_text()).split())
        print("====", p.replace(APP,"{id}"), "->", page.url.replace(BASE,"").replace(APP,"{id}")); 
        for k in ["LIC-2026-000001","Approved","Active","Valid"]:
            i=t.find(k); print("   ", k, "->", t[max(0,i-80):i+160] if i>=0 else "NOT SHOWN")
        await page.screenshot(path=f"shots/k7_applicant_{p.strip('/').replace(APP,'app').replace('/','_')}.png", full_page=True)
    lic=m.get_by_role("row").filter(has_text="LIC-2026-000001")
    if await lic.count():
        print("LICENCE ROW:", (await lic.first.inner_text()).replace("\n"," | ")[:300])
asyncio.run(run(main))
