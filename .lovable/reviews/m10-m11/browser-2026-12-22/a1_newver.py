from lib import *
M='1e248dc0-c559-48d7-bcf3-70d6ec5db99a'
async def main(b):
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-methodology/"+M,wait_until="domcontentloaded")
        await expect(page.get_by_role("button",name="Activate",exact=True)).to_be_disabled()
        await page.get_by_role("button",name="New version",exact=True).click()
        d=page.get_by_role("dialog")
        await d.locator("#new-version-number").fill("2.0")
        await d.locator("#new-version-rationale").fill("Version 2.0 adds structured facts, source expectations and a materiality basis to the risk-based methodology.")
        await d.get_by_role("button",name="Create draft version").click()
        await expect(page).not_to_have_url(re.compile(M),timeout=30000)
        nid=page.url.split("/")[-1].split("?")[0]; open("r_m20.txt","w").write(nid); print("NEW",nid)
        await expect(page.get_by_role("tablist").first).to_be_visible()
        print((await page.locator("main").aria_snapshot())[:5000])
        await page.screenshot(path=str(SHOTS/"a1_newver.png"))
    except Exception:
        await fail(page); raise
asyncio.run(run(main))
