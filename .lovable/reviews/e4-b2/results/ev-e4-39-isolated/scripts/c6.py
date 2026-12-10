from lib import *
import re, subprocess
def q(sql): return subprocess.run(["psql",os.environ["DATABASE_URL"],"-Atc",sql],capture_output=True,text=True).stdout.strip()
SEC="Co-operative Financial Institutions"; SVC="Change of Registered Office"
async def main(b):
    ctx,page=await login(b, 'superadmin'); page.set_default_timeout(12000)
    if not q(f"select 1 from services where name='{SVC}'"):
        await page.goto(BASE+"/admin/masters/services", wait_until="domcontentloaded"); await page.wait_for_timeout(1500)
        await page.get_by_role("tab", name="Services", exact=True).click()
        await page.locator("main").get_by_role("button", name="Add Service").click()
        d=page.get_by_role("dialog"); await expect(d).to_be_visible()
        await d.get_by_role("combobox").filter(has_text="Select sector...").click(); await page.get_by_role("option", name=SEC, exact=True).click()
        await d.get_by_role("combobox").filter(has_text="Select sub-sector...").click(); await page.get_by_role("option", name="Community Co-operatives", exact=True).click()
        await d.get_by_placeholder("Enter service name...").fill(SVC)
        await d.get_by_role("button", name="Create").click(); await expect(d).to_have_count(0)
    print("service:", q(f"select name||'/'||lifecycle_stage||'/'||status||'/reg='||coalesce(regulator_id::text,'-') from services where name='{SVC}'"))
    await page.goto(BASE+"/admin/forms/create", wait_until="domcontentloaded"); await page.wait_for_timeout(2500)
    m=page.locator("main")
    print("create-form url:", page.url.replace(BASE,"")); print((await m.aria_snapshot())[:1500])
    await page.goto(BASE+"/admin/forms?tab=post_license", wait_until="domcontentloaded"); await page.wait_for_timeout(2500)
    print("post-licence forms tab buttons:", [x.strip() for x in await m.get_by_role("button").all_inner_texts() if x.strip()][:10], "| links:", [(await a.inner_text()).strip()+"->"+(await a.get_attribute("href") or "") for a in await m.get_by_role("link").all()][:8])
asyncio.run(run(main))
