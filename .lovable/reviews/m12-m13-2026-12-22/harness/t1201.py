import asyncio,sys,re
sys.path.insert(0,'/tmp/browser/m1213')
from lib import *
INST=[("Windward Trust Bank Limited","Planning Analyst One","20","2027-03-31"),("Coral Harbour Bank Limited","Planning Analyst One","12","2027-06-30"),("Meridian Commercial Bank Limited","Planning Supervisor One","6","2027-09-30")]
async def main(b):
    ctx,page=await login(b,"pa1")
    try:
        await page.goto(BASE+"/supervision/plans/new",wait_until="domcontentloaded")
        await expect(page.get_by_role("checkbox",name="Include Windward Trust Bank Limited")).to_be_visible()
        rows=await page.locator("[data-testid^='plan-row-']").all_inner_texts()
        print("rated rows:",[r.replace("\n"," | ")[:90] for r in rows])
        # negative: nothing chosen
        await page.get_by_role("button",name="Create annual plan").click()
        al=page.locator("main").get_by_role("alert").filter(has=page.get_by_role("listitem")); await expect(al).to_be_visible()
        print("NEG empty:",(await al.inner_text()).replace("\n"," / "))
        await page.locator("#ap-objective").fill("Risk-based supervision of the banking portfolio for 2027, prioritised by published prudential ratings.")
        await page.locator("#ap-scope").fill("Capital adequacy, asset quality and liquidity across the three rated banks.")
        for name,off,days,due in INST:
            await page.get_by_role("checkbox",name=f"Include {name}").click()
        # negative: officer missing / due date outside
        await page.get_by_label("Planned days for Windward Trust Bank Limited").fill("20")
        await page.get_by_label("Due date for Windward Trust Bank Limited").fill("2028-02-01")
        await page.get_by_role("button",name="Create annual plan").click()
        await expect(al).to_be_visible(); print("NEG incomplete:",(await al.inner_text()).replace("\n"," / "))
        for name,off,days,due in INST:
            await page.get_by_role("combobox",name=f"Officer for {name}").click()
            opts=await page.get_by_role("option").all_inner_texts(); print(name,"officers:",opts)
            await page.get_by_role("option",name=off,exact=True).click()
            await page.get_by_label(f"Planned days for {name}").fill(days)
            await page.get_by_label(f"Due date for {name}").fill(due)
        print(await page.get_by_test_id("plan-total-days").inner_text())
        await page.screenshot(path=str(SHOTS/"t1201_form.png"))
        await page.get_by_role("button",name="Create annual plan").click()
        await expect(page).to_have_url(re.compile(r"/supervision/plans/[0-9a-f-]{36}$"),timeout=30000)
        print("PLAN URL:",page.url)
        await expect(page.get_by_test_id("plan-activities")).to_be_visible()
        await page.reload(wait_until="domcontentloaded")
        await expect(page.get_by_test_id("plan-activities")).to_be_visible()
        print((await page.locator("main").first.inner_text())[:3500])
        await page.screenshot(path=str(SHOTS/"t1201_plan.png"))
        open('/tmp/browser/m1213/plan_url.txt','w').write(page.url.replace(BASE,""))
    except Exception:
        await fail(page,"t1201"); raise
asyncio.run(run(main))
