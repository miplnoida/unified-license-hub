import asyncio,sys,re
sys.path.insert(0,'/tmp/browser/m1213')
from lib import *
COMPS=[("capital_adequacy","Capital adequacy","50","10"),("asset_quality","Asset quality","30","20"),("liquidity","Liquidity","20","30")]
async def main(b):
    ctx,page=await login(b,"ps1")
    try:
        await page.goto(BASE+"/admin/prudential-taxonomy",wait_until="domcontentloaded")
        await expect(page.get_by_text("Assessment rating components")).to_be_visible()
        for code,label,w,o in COMPS:
            await page.get_by_role("button",name="New rating component").click()
            d=page.get_by_role("dialog")
            await d.locator("#rc-code").fill(code); await d.locator("#rc-label").fill(label)
            await d.locator("#rc-weight").fill(w); await d.locator("#rc-order").fill(o)
            await d.get_by_role("button",name="Save",exact=True).click()
            await expect(d).to_be_hidden()
            await expect(page.get_by_role("cell",name=label,exact=True)).to_be_visible()
            print("component saved",code)
        await expect(page.get_by_test_id("rating-component-weight-totals")).to_contain_text("100")
        await page.screenshot(path=str(SHOTS/"s1_components.png"))
        # pa1 creates first assessment and prints the workspace
        ctx2,p2=await login(b,"pa1")
        await p2.goto(BASE+"/prudential/assessments",wait_until="domcontentloaded")
        await p2.get_by_role("button",name="New assessment").click()
        d=p2.get_by_role("dialog")
        await d.get_by_role("combobox",name="Entity").click()
        await p2.get_by_role("option",name="Windward Trust Bank Limited").click()
        await d.get_by_role("combobox",name="Accepted return relied on").click()
        opts=p2.get_by_role("option"); print("returns:",await opts.all_inner_texts())
        await opts.nth(1).click()
        await d.get_by_role("button",name="Create",exact=True).click()
        await expect(p2).to_have_url(re.compile(r"/prudential/assessments/[0-9a-f-]{36}"),timeout=30000)
        print("ASSESSMENT",p2.url)
        await expect(p2.get_by_role("tab").first).to_be_visible()
        print((await p2.locator("main").aria_snapshot())[:5000])
    except Exception:
        await fail(page,"s1"); 
        try: await fail(p2,"s1b")
        except Exception: pass
        raise
asyncio.run(run(main))
