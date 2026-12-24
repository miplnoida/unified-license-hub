import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from h import *
S=Path(__file__).parent/"screenshots"; S.mkdir(exist_ok=True)
async def go(b):
    ctx,page=await login(b,"qa-m04-primary@qa.olras.invalid")
    try:
        await page.goto(BASE+"/post-license/new",wait_until="domcontentloaded")
        await expect(page.get_by_text("Select Licence & Service",exact=True)).to_be_visible(timeout=40000)
        await expect(page.get_by_label("Licence *",exact=True)).to_contain_text("LIC-2026-000175")
        await page.get_by_label("Service *",exact=True).click()
        await page.get_by_role("option",name="QA-B1 Licence Variation",exact=True).click()
        await expect(page.get_by_text("1 form(s) found",exact=True)).to_be_visible()
        await page.get_by_role("button",name="Proceed to Application",exact=True).click()
        await expect(page).to_have_url(re.compile(r"/post-licensee/applications/"),timeout=40000)
        print("draft",page.url)
        await page.get_by_role("button",name="Start",exact=True).click()
        for l,v in [("Current activity or licence condition","Consumer credit to individuals only"),("Proposed activity or licence condition","Consumer credit to individuals and small businesses"),("Reason for the variation","Members have asked for small business credit")]:
            await page.locator("main").get_by_role("textbox",name=re.compile(re.escape(l))).fill(v)
        print(await page.locator("main").aria_snapshot())
        await page.screenshot(path=str(S/"form.png"))
    except Exception: await fail(page,S); raise
asyncio.run(run(go))
