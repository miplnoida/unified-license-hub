from n_lib import *
A=open('r_a2.txt').read().strip()
async def main(b):
    ctx,page=await login(b,"amloff")
    try:
        tp=await open_wf(page,A)
        for label,ri,ji in (("TEST ONLY control dimension",1,1),("AML_TECH_CERT_INHERENT",1,1),("AML_TECH_CERT_INHERENT_B",1,1),("AML_TECH_CERT_INHERENT_C",1,1)):
            await do_dim(page,tp,label,ri,ji); print("dimension done",label)
        await page.get_by_role("tab",name="Calculation").click()
        tp=page.get_by_role("tabpanel"); await expect(tp.get_by_role("heading").first).to_be_visible()
        print((await tp.aria_snapshot())[:5000])
        print("HEADER", (await page.locator("main").aria_snapshot())[1200:3200])
    except Exception: await fail(page,"n1"); raise
asyncio.run(run(main))
