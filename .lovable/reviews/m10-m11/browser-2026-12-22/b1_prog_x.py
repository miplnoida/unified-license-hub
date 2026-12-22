from lib import *
async def main(b):
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-assessment-programmes",wait_until="domcontentloaded")
        await expect(page.get_by_role("heading",level=1)).to_be_visible()
        s=await page.locator("main").aria_snapshot(); i=s.find("heading"); print(s[i:i+2500])
        btn=page.locator("main").get_by_role("button",name=re.compile("new|create",re.I)).first
        await btn.click()
        d=page.get_by_role("dialog"); await expect(d).to_be_visible()
        print((await d.aria_snapshot())[:3000])
    except Exception:
        await fail(page); raise
asyncio.run(run(main))
