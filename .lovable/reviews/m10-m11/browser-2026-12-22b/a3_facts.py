from lib import *
from api2 import *
M=open('r_m20.txt').read().strip()
FACTS=[("CROSS_BORDER_TRANSFER_SHARE","Cross-border transfers as a share of total transfers","Share of the value of outgoing and incoming transfers that crossed a border in the reporting period.","percentage","%","Value of cross-border transfers","Value of all transfers","Latest completed quarter","RETURN, FORM"),
       ("HIGH_RISK_CUSTOMER_COUNT","Customers rated high risk","Number of active customers the institution rates as high risk at the period end.","integer","customers","","","Latest completed quarter","RETURN, MANUAL")]
async def choose(page,d,sel,name):
    await d.locator(sel).click()
    lb=page.get_by_role("listbox"); await expect(lb.get_by_role("option",name=name,exact=True)).to_be_visible()
    await lb.get_by_role("option",name=name,exact=True).click()
async def main(b):
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-methodology/"+M,wait_until="domcontentloaded")
        await page.get_by_role("tab",name="Evidence & Facts").click()
        for code,label,desc,typ,unit,num,den,per,src in FACTS:
            await page.get_by_role("button",name="Add fact definition").click()
            d=page.get_by_role("dialog"); await expect(d).to_be_visible()
            await d.locator("#f-code").fill(code); await d.locator("#f-label").fill(label); await d.locator("#f-desc").fill(desc)
            await expect(d.locator("#f-status")).to_be_enabled()
            await choose(page,d,"#f-status","Defined")
            await choose(page,d,"#f-type",typ)
            await choose(page,d,"#f-attr","Declared")
            await d.locator("#f-unit").fill(unit); await d.locator("#f-num").fill(num); await d.locator("#f-den").fill(den)
            await d.locator("#f-period").fill(per); await d.locator("#f-source").fill(src)
            await d.get_by_role("button",name="Add fact definition").click()
            await expect(d).to_be_hidden()
            await expect(page.get_by_role("tabpanel").get_by_text(code).first).to_be_visible()
            print("fact added",code)
        print((await page.get_by_role("tabpanel").aria_snapshot())[:2500])
        await page.screenshot(path=str(SHOTS/"a3_facts.png"))
    except Exception:
        await fail(page); raise
asyncio.run(run(main))
