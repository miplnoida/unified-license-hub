from ex import *
from t1203b import opn,U,rid
async def main(b):
    _,ps1=await login(b,"ps1")
    m,p=await opn(ps1,"Report"); await expect(p.get_by_text("PUBLISHED REPORT")).to_be_visible()
    await expect(p.get_by_text("Supervisory letters (3)")).to_be_visible()
    print((await p.inner_text()).replace("\n"," | ")[:2500]); print([x for x in await p.get_by_role("button").all_inner_texts() if x.strip()])
    await p.get_by_role("button",name="New version").click()
    print("AFTER:",(await ps1.locator("body").inner_text()).replace("\n"," | ")[-1800:])
asyncio.run(run(main))
