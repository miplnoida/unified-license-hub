from ex import *
from t1203b import opn,U,rid
async def main(b):
    _,ps1=await login(b,"ps1")
    m,p=await opn(ps1,None); print([x for x in await m.get_by_role("button").all_inner_texts() if x.strip()][:6])
    if await m.get_by_role("button",name="Move back").count():
        await m.get_by_role("button",name="Move back").click()
        d=ps1.get_by_role("dialog"); await expect(d).to_be_visible(); print((await d.inner_text()).replace("\n"," | ")[:900]); print(await d.get_by_role("button").all_inner_texts())
        for i in range(await d.locator("textarea").count()): await d.locator("textarea").nth(i).fill("Review was closed by a direct status change during a refusal test, without closure approval; returning it to monitoring.")
        await d.get_by_role("button").filter(has_not_text=re.compile("Cancel|Close")).last.click()
        print(await tst(ps1))
        m,p=await opn(ps1,None); print((await m.inner_text()).replace("\n"," | ")[:200])
asyncio.run(run(main))
