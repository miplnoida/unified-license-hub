from lib import *
P=open('r_prog.txt').read().strip()
async def main(b):
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-assessment-programmes/"+P,wait_until="domcontentloaded")
        await page.get_by_role("button",name="Add programme").click()
        d=page.get_by_role("dialog"); await expect(d).to_be_visible()
        await d.get_by_role("textbox",name="Programme code").fill("PERIODIC_FULL")
        await d.get_by_role("textbox",name="Label").fill("Periodic full-scope assessment")
        await d.get_by_role("textbox",name="Description").fill("Full-scope AML/CFT risk assessment carried out on the regular supervisory cycle.")
        await d.get_by_role("spinbutton",name="Recurrence (months)").fill("12")
        for n in ["Conditional","Enhanced"]: await d.get_by_role("checkbox",name=n).click()
        await d.get_by_role("textbox",name="Guidance for officers").fill("State the review period covered by the information requested from the institution.")
        await d.get_by_role("textbox",name="Reason").fill("Standard periodic programme for the 2027 cycle.")
        await d.get_by_role("button",name="Add programme").click()
        await expect(d).to_be_hidden()
        await expect(page.get_by_text("PERIODIC_FULL").first).to_be_visible()
        s=await page.locator("main").aria_snapshot(); i=s.find("heading"); print(s[i:i+3000])
    except Exception:
        await fail(page); raise
asyncio.run(run(main))
