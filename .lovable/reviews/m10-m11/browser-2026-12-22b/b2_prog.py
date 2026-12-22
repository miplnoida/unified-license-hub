from lib import *
async def main(b):
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-assessment-programmes",wait_until="domcontentloaded")
        await page.get_by_role("button",name="Create programme package").click()
        d=page.get_by_role("dialog"); await expect(d).to_be_visible()
        await d.get_by_role("textbox",name="Package code").fill("FSRA-AML-PROG-2027")
        await d.get_by_role("textbox",name="Name").fill("FSRA AML/CFT assessment programmes 2027")
        await d.get_by_role("combobox",name="Regulator").click()
        print(await page.get_by_role("option").all_inner_texts())
        await page.get_by_role("option",name="Saint Lucia Financial Services Regulatory Authority").click()
        await d.get_by_role("textbox",name="Effective from").fill("2026-12-22")
        await d.get_by_role("textbox",name="Description").fill("Periodic and event-driven AML/CFT assessments run by the FSRA.")
        await d.get_by_role("textbox",name="Reason").fill("Programme package for the 2027 AML/CFT supervisory cycle.")
        await d.get_by_role("button",name="Create package").click()
        await expect(page).to_have_url(re.compile(r"assessment-programmes/[0-9a-f-]{36}"),timeout=30000)
        pid=page.url.split("/")[-1].split("?")[0]; open("r_prog.txt","w").write(pid); print("PROG",pid)
        await expect(page.get_by_role("heading",level=1)).to_be_visible()
        s=await page.locator("main").aria_snapshot(); i=s.find("heading"); print(s[i:i+3500])
        await page.locator("main").get_by_role("button",name=re.compile("programme",re.I)).first.click()
        d=page.get_by_role("dialog"); await expect(d).to_be_visible()
        print((await d.aria_snapshot())[:3500])
    except Exception:
        await fail(page); raise
asyncio.run(run(main))
