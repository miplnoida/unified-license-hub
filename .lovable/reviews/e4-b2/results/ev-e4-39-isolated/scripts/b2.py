from lib import *
import re, subprocess
def q(sql): return subprocess.run(["psql",os.environ["DATABASE_URL"],"-Atc",sql],capture_output=True,text=True).stdout.strip()
REG="Co-operatives Supervision Division"; SEC="Co-operative Financial Institutions"; SUB="Community Co-operatives"; CAT="Savings and Credit Co-operative"
CNT="select (select count(*) from regulators)||'/'||(select count(*) from sectors)||'/'||(select count(*) from sub_sectors)||'/'||(select count(*) from categories)||'/'||(select count(*) from fee_configurations)"
async def outcome(page, dlg, tag):
    await page.wait_for_timeout(2500)
    toasts=[t.strip().replace("\n"," ")[:160] for t in await page.locator("[data-sonner-toast]").all_inner_texts()]
    inline=[t.strip()[:120] for t in await dlg.locator(".text-destructive, [role=alert]").all_inner_texts() if t.strip() and t.strip()!="*"] if await dlg.count() else []
    sw=[(await x.inner_text())[:200].replace("\n"," ") for x in await page.locator(".swal2-popup").all()]
    print(f"[{tag}] dialog still open={await dlg.count()>0} | toasts={toasts} | inline={inline} | popup={sw} | counts={q(CNT)}")
    await page.screenshot(path=f"shots/b2_{tag}.png")
    for x in await page.locator(".swal2-popup .swal2-confirm").all(): await x.click()
    await page.keyboard.press("Escape"); await page.wait_for_timeout(600)
async def pick(page, dlg, placeholder, option):
    await dlg.get_by_role("combobox").filter(has_text=placeholder).click()
    await page.get_by_role("option", name=option, exact=True).click()
async def main(b):
    ctx,page=await login(b, 'superadmin'); page.set_default_timeout(12000)
    print("counts before (regulators/sectors/sub-sectors/categories/fees):", q(CNT))
    try:
        for tag,name,code in [("regulator_duplicate",REG,"CSD"),("regulator_duplicate_code","Friendly Societies Supervision Unit","CSD"),("regulator_empty","","")]:
            await page.goto(BASE+"/admin/regulators", wait_until="domcontentloaded")
            await page.get_by_role("button", name="Add Regulator").click()
            dlg=page.get_by_role("dialog")
            await dlg.get_by_placeholder("e.g. Securities Commission").fill(name)
            await dlg.get_by_placeholder("e.g. SEC", exact=True).fill(code)
            btn=dlg.get_by_role("button").filter(has_text=re.compile("^Create$"))
            if await btn.is_disabled(): print(f"[{tag}] Create button disabled | counts={q(CNT)}"); await page.keyboard.press("Escape"); continue
            await btn.click(); await outcome(page, dlg, tag)
        for tab,label,parents,name in [("Sectors","Sector",[("Select regulator...",REG)],SEC),("Sub-Sectors","Sub-Sector",[("Select sector...",SEC)],SUB),("Categories","Category",[("Select sector...",SEC),("Select sub-sector...",SUB)],CAT)]:
            for variant,val in [("duplicate",name),("duplicate_other_case",name.upper()),("empty","")]:
                tag=f"{label.lower()}_{variant}"
                await page.goto(BASE+"/admin/masters/sectors", wait_until="domcontentloaded")
                await page.get_by_role("tab", name=tab, exact=True).click()
                await page.get_by_role("button", name=f"Add {label}", exact=True).click()
                dlg=page.get_by_role("dialog"); await expect(dlg).to_be_visible()
                for ph,opt in parents:
                    if await dlg.get_by_role("combobox").filter(has_text=ph).count(): await pick(page, dlg, ph, opt)
                await dlg.get_by_placeholder(f"Enter {label.lower()} name...").fill(val)
                btn=dlg.get_by_role("button").filter(has_text=re.compile("^Create$"))
                if await btn.is_disabled(): print(f"[{tag}] Create button disabled | counts={q(CNT)}"); await page.keyboard.press("Escape"); continue
                await btn.click(); await outcome(page, dlg, tag)
        print("counts after:", q(CNT))
    except Exception:
        print("FAILED at", page.url); await snap(page, 1500); await page.screenshot(path="shots/failure.png"); import traceback; print("ERR:", traceback.format_exc().splitlines()[-1][:300]); sys.exit(1)
asyncio.run(run(main))
