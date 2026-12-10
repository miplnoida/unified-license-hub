from lib import *
REG="Co-operatives Supervision Division"; SEC="Co-operative Financial Institutions"; SUB="Community Co-operatives"; CAT="Savings and Credit Co-operative"
async def pick(page, dlg, placeholder, option):
    await dlg.get_by_role("combobox").filter(has_text=placeholder).click()
    await page.get_by_role("option", name=option, exact=True).click()
async def main(b):
    ctx,page=await login(b, 'superadmin')
    try:
        await page.goto(BASE+"/admin/regulators", wait_until="domcontentloaded")
        await page.get_by_role("button", name="Add Regulator").click()
        dlg=page.get_by_role("dialog")
        await dlg.get_by_placeholder("e.g. Securities Commission").fill(REG)
        await dlg.get_by_placeholder("e.g. SEC", exact=True).fill("CSD")
        await dlg.get_by_placeholder("Optional description...").fill("Supervises co-operative financial institutions for the certification environment")
        await dlg.screenshot(path="shots/s1_regulator_dialog.png")
        await dlg.get_by_role("button").filter(has_text=re.compile("^Create$")).click()
        await expect(dlg).to_have_count(0)
        await expect(page.get_by_role("cell", name=REG)).to_be_visible()
        print("regulator created")
        for tab,label,parents,name in [("Sectors","Sector",[("Select regulator...",REG)],SEC),("Sub-Sectors","Sub-Sector",[("Select sector...",SEC)],SUB),("Categories","Category",[("Select sector...",SEC),("Select sub-sector...",SUB)],CAT)]:
            await page.goto(BASE+"/admin/masters/sectors", wait_until="domcontentloaded")
            await page.get_by_role("tab", name=tab, exact=True).click()
            await page.get_by_role("button", name=f"Add {label}", exact=True).click()
            dlg=page.get_by_role("dialog")
            await expect(dlg).to_be_visible()
            for ph,opt in parents:
                if await dlg.get_by_role("combobox").filter(has_text=ph).count():
                    await pick(page, dlg, ph, opt)
            await dlg.get_by_placeholder(f"Enter {label.lower()} name...").fill(name)
            await dlg.screenshot(path=f"shots/s1_{label}_dialog.png")
            await dlg.get_by_role("button").filter(has_text=re.compile("^Create$")).click()
            await expect(dlg).to_have_count(0)
            await page.get_by_placeholder(re.compile("Search")).first.fill(name)
            await expect(page.get_by_role("cell", name=name, exact=True)).to_be_visible()
            print(label, "created")
        await page.reload(wait_until="domcontentloaded")
        await page.screenshot(path="shots/s1_done.png")
    except Exception:
        print("FAILED at", page.url); await snap(page, 5000); await page.screenshot(path="shots/failure.png"); raise
import re
asyncio.run(run(main))
