from lib import *
import sys
EQ,AS,TAG=sys.argv[1],sys.argv[2],sys.argv[3]
LI=str(int(AS)-int(EQ))
URL=open("r_filing.txt").read().strip()
async def main(b):
    ctx,page=await login(b,"inst1")
    try:
        await page.goto(URL,wait_until="domcontentloaded")
        await page.get_by_role("button",name=re.compile(r"^1\. International Banks - Balance Sheet")).click()
        await expect(page.get_by_role("heading",name="1 ASSETS - BS")).to_be_visible()
        a=page.get_by_role("spinbutton").first
        print("assets field before:",await a.input_value())
        await a.fill(AS); await a.blur()
        await page.get_by_role("button",name=re.compile(r"^B\s*2 LIABILITIES - BS")).click()
        await expect(page.get_by_role("heading",name="2 LIABILITIES - BS")).to_be_visible()
        l=page.get_by_role("spinbutton").first
        await l.fill(LI); await l.blur()
        await page.get_by_role("button",name=re.compile(r"^C\s*3 CAPITAL ACCOUNTS - BS")).click()
        await expect(page.get_by_role("heading",name="3 CAPITAL ACCOUNTS - BS")).to_be_visible()
        e=page.get_by_role("spinbutton").first
        print("equity field before:",await e.input_value())
        await e.fill(EQ); await e.blur()
        mk=page.get_by_role("button",name="Mark form complete").first
        await mk.click()
        await expect(page.get_by_text(re.compile("1 of 1 form completed"))).to_be_visible()
        await page.get_by_role("button",name="Review & submit").first.click()
        await expect(page.get_by_text("I confirm the above declaration")).to_be_visible()
        sub=page.get_by_role("button",name="Submit return")
        await expect(sub).to_be_disabled(); print("submit disabled before declaration: ok")
        await page.get_by_role("button",name="Validate return").click()
        await expect(page.get_by_text(re.compile("blocking error"))).to_be_hidden()
        await page.get_by_role("checkbox").last.click()
        await expect(sub).to_be_enabled()
        await sub.click()
        await expect(page.get_by_text(re.compile("Under review",re.I)).first).to_be_visible()
        await page.screenshot(path=str(SHOTS/f"f3_submitted_{TAG}.png"))
        print("submitted",TAG)
    except Exception:
        await fail(page); raise
asyncio.run(run(main))
