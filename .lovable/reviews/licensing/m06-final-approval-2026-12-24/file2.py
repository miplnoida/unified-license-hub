import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from h import *
S=Path(__file__).parent/"screenshots"; S.mkdir(exist_ok=True)
A="4d72c665-fc0b-4c1c-8d38-8aac6c103f94"
async def go(b):
    ctx,page=await login(b,"qa-m04-primary@qa.olras.invalid")
    m=page.locator("main")
    try:
        await page.goto(BASE+f"/post-licensee/applications/{A}/forms",wait_until="domcontentloaded")
        st=m.get_by_role("button",name=re.compile("^(Start|Continue)$"))
        box=m.locator("textarea")
        await expect(st.or_(box.first)).to_be_visible(timeout=40000)
        if await st.count(): await st.click()
        await expect(box).to_have_count(3)
        for i,v in enumerate(["Consumer credit to individuals only","Consumer credit to individuals and small businesses","Members have asked for small business credit"]): await box.nth(i).fill(v)
        await m.get_by_role("button",name="Submit",exact=True).click()
        rv=m.get_by_role("button",name="Review Application"); cf=m.get_by_role("button",name="Confirm & Proceed")
        await expect(rv.or_(cf)).to_be_visible(timeout=30000)
        if await rv.count(): await rv.click()
        await expect(cf).to_be_visible(timeout=30000)
        for c in await m.get_by_role("checkbox").all():
            if await c.get_attribute("aria-checked")!="true": await c.click()
        await cf.click()
        sb=m.get_by_role("button",name="Submit Application")
        await expect(sb).to_be_enabled(timeout=30000); await page.screenshot(path=str(S/"before_submit.png")); await sb.click()
        await expect(page).to_have_url(re.compile(r"/applications(\?|$|/?$)"),timeout=40000); print("submitted ->",page.url)
        await page.screenshot(path=str(S/"submitted.png"))
    except Exception: await fail(page,S); raise
asyncio.run(run(go))
