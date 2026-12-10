from lib import *
import re
PLAN=json.loads(os.environ["PLAN"])
REG="Co-operatives Supervision Division"
async def main(b):
    ctx,page=await login(b, 'superadmin')
    try:
        for who in PLAN:
            email=CREDS[who]['email']
            await page.goto(BASE+"/admin/users", wait_until="domcontentloaded")
            m=page.locator("main")
            await m.get_by_placeholder("Search employees...").fill(email)
            row=m.get_by_role("row").filter(has_text=email)
            await expect(row).to_have_count(1)
            await row.get_by_role("button", name="Row actions").click()
            await page.get_by_role("menuitem", name="Edit profile").click()
            d=page.get_by_role("dialog", name="Edit Employee Profile")
            await d.get_by_role("combobox").filter(has_text=re.compile("Not assigned")).click()
            await page.get_by_role("option", name=REG, exact=True).click()
            await d.screenshot(path=f"shots/s7_profile_{who}.png")
            await d.get_by_role("button", name="Save Changes").click()
            await expect(d).to_have_count(0)
            await page.reload(wait_until="domcontentloaded")
            await m.get_by_placeholder("Search employees...").fill(email)
            await expect(m.get_by_role("row").filter(has_text=email)).to_contain_text(REG)
            print(who, "regulator saved:", (await m.get_by_role("row").filter(has_text=email).inner_text()).replace("\n"," | ")[:200])
    except Exception:
        print("FAILED at", page.url); await snap(page, 3000); await page.screenshot(path="shots/failure.png"); raise
asyncio.run(run(main))
