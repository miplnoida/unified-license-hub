from lib import *
import sys
EQ,AS=sys.argv[1],sys.argv[2]
URL=open("r_filing.txt").read().strip()
async def main(b):
    ctx,page=await login(b,"inst1")
    try:
        await page.goto(URL,wait_until="domcontentloaded")
        await page.get_by_role("button",name=re.compile(r"^1\. International Banks - Balance Sheet")).click()
        await expect(page.get_by_role("heading",name="1 ASSETS - BS")).to_be_visible()
        a=page.get_by_role("spinbutton").first
        await a.fill(AS); await a.blur()
        await page.get_by_role("button",name=re.compile(r"^C\s*3 CAPITAL ACCOUNTS - BS")).click()
        await expect(page.get_by_role("heading",name="3 CAPITAL ACCOUNTS - BS")).to_be_visible()
        e=page.get_by_role("spinbutton").first
        await e.fill(EQ); await e.blur()
        await page.screenshot(path=str(SHOTS/f"f2_capital_{EQ}.png"))
        btns=[await x.inner_text() for x in await page.locator("main").get_by_role("button").all()]
        print("buttons:",[x.strip()[:40] for x in btns][-14:])
        await page.get_by_role("button",name=re.compile("Save & continue to review")).click()
        await expect(page.get_by_text("I confirm the above declaration")).to_be_visible()
        print((await page.locator("main").inner_text())[-1500:])
        await page.screenshot(path=str(SHOTS/f"f2_review_{EQ}.png"))
    except Exception:
        await fail(page); raise
asyncio.run(run(main))
