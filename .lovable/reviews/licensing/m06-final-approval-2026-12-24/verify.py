import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from h import *
S=Path(__file__).parent/"screenshots"; A="4d72c665-fc0b-4c1c-8d38-8aac6c103f94"; L="d8c9c93f-feb3-4277-b38a-a34acf2d1886"
async def go(b):
    ctx,page=await login(b,"licensing_supervisor",quiet=True)
    try:
        for n in (1,2):
            await page.goto(BASE+f"/licenses/{L}",wait_until="domcontentloaded")
            await expect(page.get_by_text("LIC-2026-000175").first).to_be_visible(timeout=40000)
            v=page.get_by_text("Consumer credit to individuals and small businesses").first
            if not await v.count():
                for t in await page.get_by_role("tab").all(): 
                    nm=(await t.inner_text()).strip()
                    await t.click(); await expect(t).to_have_attribute("aria-selected","true")
                    try: await expect(v).to_be_visible(timeout=4000); print("found under tab",nm); break
                    except AssertionError: pass
            await expect(v).to_be_visible(); await v.scroll_into_view_if_needed(); print("staff licence view ok, load",n)
        await page.screenshot(path=str(S/"licence_variation.png"))
    except Exception: await fail(page,S,"licence"); raise
    c2,q=await login(b,"qa-m04-primary@qa.olras.invalid",quiet=True)
    try:
        await q.goto(BASE+f"/applications/{A}",wait_until="domcontentloaded")
        await expect(q.get_by_text(re.compile("^Approved$")).first).to_be_visible(timeout=40000); await q.screenshot(path=str(S/"company_view.png")); print("company sees Approved after new sign-in")
        r=await api(q,"GET",f"/rest/v1/licenses?id=eq.{L}&select=license_number,status,valid_until"); print(r)
        r=await api(q,"PATCH",f"/rest/v1/licenses?id=eq.{L}",{"conditions":"changed directly"}); print("direct edit by company:",r)
    except Exception: await fail(q,S,"company"); raise
asyncio.run(run(go))
