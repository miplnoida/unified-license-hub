from lib import *
import re, subprocess
def q(sql): return subprocess.check_output(["psql","-Atc",sql]).decode().strip()
NAME="Co-operative Annual Return Cover Sheet"
async def main(b):
    ctx,page=await login(b,'superadmin'); m=page.locator("main")
    await page.goto(BASE+"/admin/forms?tab=pre_license", wait_until="domcontentloaded")
    await m.get_by_placeholder("Search by form name...").fill(NAME)
    row=m.get_by_role("row").filter(has_text=NAME); await expect(row).to_have_count(1)
    cb=row.get_by_role("combobox"); await cb.click()
    print("status options:", await page.get_by_role("option").all_inner_texts())
    await page.get_by_role("option", name=re.compile("Archived|Inactive", re.I)).first.click()
    d=page.locator("[role=dialog],[role=alertdialog],.swal2-popup").first
    await expect(d).to_be_visible(); print("DLG:", " ".join((await d.inner_text()).split())[:200])
    await d.get_by_role("button").filter(has_text=re.compile("Confirm|Yes|Archive")).last.click()
    await page.wait_for_timeout(2500)
    print("toasts:", await page.locator("[data-sonner-toast]").all_inner_texts(), "| stored:", q(f"select status from form_templates where name='{NAME}'"))
asyncio.run(run(main))
