from pkg import *
from asmt import open_pick, create
from api2 import *
import k1_calc_lib as K
M13=open('r_m13.txt').read().strip()
async def main(b):
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-calculation",wait_until="domcontentloaded")
        await page.locator("main").get_by_role("combobox").first.click()
        await page.get_by_role("listbox").get_by_role("option",name=re.compile(r"CERT.*v13\b")).first.click()
        await page.get_by_role("row").filter(has_text="DRAFT").get_by_role("button",name="Open").click()
        await expect(page.get_by_role("tab",name="Parameters")).to_be_visible()
        await K.finish(page,"13",False)
    except Exception: await fail(page,"l1a"); raise
    await ctx.close()
    ctx,page=await login(b,"amlhead")
    try: await K.approve(page,"13")
    except Exception: await fail(page,"l1b"); raise
    await ctx.close()
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-methodology/"+M13,wait_until="domcontentloaded")
        await page.get_by_role("button",name="Activate",exact=True).click()
        d=page.get_by_role("dialog"); await d.locator("#activate-rationale").fill("Version 13 enters into force for merchant banks.")
        await d.get_by_role("button",name="Activate version").click(); await expect(d).to_be_hidden(timeout=20000)
        await expect(page.get_by_text("ACTIVE",exact=True).first).to_be_visible(); print("v13 activated")
    except Exception: await fail(page,"l1c"); raise
    await ctx.close()
    ctx,page=await login(b,"amloff")
    try:
        await open_pick(page)
        mm=page.get_by_test_id("aml-policy-basis-mismatch"); await expect(mm).to_be_visible(timeout=20000)
        print("MISMATCH SHOWN:",await mm.inner_text())
        await expect(page.get_by_role("button",name="Continue")).to_be_disabled()
        await page.screenshot(path=str(SHOTS/"l1_mismatch.png"))
    except Exception: await fail(page,"l1d"); raise
    await ctx.close()
    ctx,page=await login(b,"amlcfg")
    try:
        pid=await new_version(page,'df8d1d5a-0d62-43e4-a989-077f657f49dd',"1.3","Version 1.3 binds certification methodology version 13 for merchant banks and its scoring set-up.")
        open("r_pkg13.txt","w").write(pid); print("PKG13",pid)
        await bind(page,"Methodology",re.compile(r"AML_TECH_CERT_METHOD 13 "),"Bind methodology version 13, the version in force for merchant banks.")
        await bind(page,"Calculation policy",re.compile(r"AML_TECH_CERT_METHOD 13 calculation"),"Bind the approved scoring set-up of methodology version 13.")
        await submit(page)
    except Exception: await fail(page,"l1e"); raise
    await ctx.close()
    ctx,page=await login(b,"amlhead")
    try: await approve_activate(page,pid); print("package 1.3 activated")
    except Exception: await fail(page,"l1f"); raise
    await ctx.close()
    ctx,page=await login(b,"amloff")
    try:
        aid=await create(page,pfrom="2026-07-01",pto="2026-12-31"); open("r_a2.txt","w").write(aid); print("A2",aid)
        await expect(page.get_by_role("heading",level=1)).to_be_visible()
        s=await page.locator("main").aria_snapshot(); print(s[:7000])
        await page.screenshot(path=str(SHOTS/"l1_a2.png"))
    except Exception: await fail(page,"l1g"); raise
asyncio.run(run(main))
