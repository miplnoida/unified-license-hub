from lib import *
MID=open("r_m10.txt").read().strip()
async def main(b):
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-methodology",wait_until="domcontentloaded")
        await expect(page.get_by_role("heading",level=1)).to_be_visible()
        await expect(page.get_by_text("AML-CFT-RBA").first).to_be_visible()
        s=await page.locator("main").aria_snapshot(); print("REGISTER\n",s[:3500])
        await page.goto(BASE+"/admin/supervisory-methodology/"+MID,wait_until="domcontentloaded")
        await expect(page.get_by_role("tablist").first).to_be_visible()
        s=await page.locator("main").aria_snapshot(); print("DETAIL\n",s[:6000])
        await page.screenshot(path=str(SHOTS/"x_meth_detail.png"))
    except Exception:
        await fail(page); raise
asyncio.run(run(main))
