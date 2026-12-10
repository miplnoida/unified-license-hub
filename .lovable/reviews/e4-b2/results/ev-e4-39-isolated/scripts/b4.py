from lib import *
import re, subprocess, urllib.request, urllib.error
def q(sql): return subprocess.run(["psql",os.environ["DATABASE_URL"],"-Atc",sql],capture_output=True,text=True).stdout.strip()
CNT="select count(*) from fee_configurations"
async def main(b):
    ctx,page=await login(b, 'superadmin'); page.set_default_timeout(12000)
    print("fees before:", q(CNT))
    try:
        for tag,name,amt,withcat in [("fee_no_category","Co-operative Annual Supervision Fee","1200",False),("fee_no_name","","1200",True),("fee_negative_amount","Co-operative Annual Supervision Fee","-50",True),("fee_no_amount","Co-operative Annual Supervision Fee","",True),("fee_duplicate","Co-operative Licence Application Fee","750",True)]:
            await page.goto(BASE+"/admin/fees", wait_until="domcontentloaded")
            await page.locator("main").get_by_role("button", name="Add Fee").click()
            d=page.get_by_role("dialog", name="New Fee Configuration"); await expect(d).to_be_visible()
            async def sel(label, opt):
                await d.get_by_text(label, exact=True).locator("xpath=following::button[@role='combobox'][1]").click()
                await page.get_by_role("option", name=opt, exact=True).first.click()
            if withcat:
                await sel("Sector","Co-operative Financial Institutions"); await sel("Sub-Sector","Community Co-operatives"); await sel("Category *","Savings and Credit Co-operative")
            if not await d.get_by_placeholder("e.g. Application Fee").count(): await d.get_by_role("switch").first.click()
            await d.get_by_placeholder("e.g. Application Fee").fill(name)
            if tag!="fee_no_name" or True:
                await d.get_by_text("Select fee types...").click()
                await page.get_by_role("option", name="Application Fee (APPLICATION_FEE)", exact=True).click()
                await d.get_by_text("Fee Name *").click()
            cur=d.get_by_text("Currency", exact=True).locator("xpath=following::button[@role='combobox'][1]"); await cur.click()
            await page.get_by_role("option", name=re.compile("^XCD")).click()
            await d.get_by_placeholder("0.00").first.fill(amt)
            btn=d.get_by_role("button", name="Create Fee")
            if await btn.is_disabled():
                print(f"[{tag}] Create Fee disabled | fees={q(CNT)}"); await d.screenshot(path=f"shots/b4_{tag}.png"); continue
            await btn.click(); await page.wait_for_timeout(2500)
            msg=[t.strip().replace("\n"," ")[:170] for t in await page.locator("[role=status], [data-sonner-toast], li[role=status]").all_inner_texts() if t.strip()]
            inline=[t.strip()[:100] for t in await d.locator(".text-destructive").all_inner_texts() if t.strip() and t.strip()!="*"] if await d.count() else []
            print(f"[{tag}] dialog open={await d.count()>0} | message={msg[:2]} | inline={inline[:3]} | amount box={await d.get_by_placeholder('0.00').first.input_value() if await d.count() else '-'} | fees={q(CNT)}")
            await page.screenshot(path=f"shots/b4_{tag}.png")
        print("fees after:", q(CNT), "|", q("select string_agg(fee_name||' '||coalesce(amount::text,'?')||' '||coalesce(currency,'?'),'; ') from fee_configurations where regulator_id='22ac9416-074c-458d-a837-40e26a6c9384'"))
    except Exception:
        print("FAILED at", page.url); await snap(page, 1200); await page.screenshot(path="shots/failure.png"); import traceback; print("ERR:", traceback.format_exc().splitlines()[-1][:300]); sys.exit(1)
asyncio.run(run(main))
