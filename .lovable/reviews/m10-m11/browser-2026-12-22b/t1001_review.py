from lib import *
import sys
WHO,ACTION,REASON=sys.argv[1],sys.argv[2],sys.argv[3]
FID=open("r_filing.txt").read().strip().split("/")[-1]
async def main(b):
    ctx,page=await login(b,WHO)
    try:
        await page.goto(BASE+"/returns/filings/"+FID,wait_until="domcontentloaded")
        await expect(page.get_by_role("heading",level=1)).to_be_visible()
        m=page.locator("main")
        for i in range(4):
            names=[(await x.inner_text()).strip() for x in await m.get_by_role("button").all()]
            print("buttons:",[n for n in names if n][:14])
            ta=page.get_by_placeholder(re.compile("Enter the review or approval rationale"))
            if await ta.count(): await ta.fill(REASON)
            tgt=m.get_by_role("button",name=re.compile(ACTION,re.I))
            if await tgt.count():
                await tgt.first.click(); print("clicked",ACTION); break
            st=m.get_by_role("button",name=re.compile("Start review|Assign to me",re.I))
            await st.first.click(); print("clicked Start review")
            await expect(m.get_by_role("button",name=re.compile(ACTION,re.I)).first).to_be_visible()
        await expect(page.get_by_text(re.compile(sys.argv[4],re.I)).first).to_be_visible()
        if await page.get_by_text("Equity to Assets Ratio").count():
            row=page.get_by_role("row").filter(has_text="Equity to Assets Ratio").first
            print("ratio row:",(await row.inner_text()).replace("\n"," | ")[:200])
        await page.screenshot(path=str(SHOTS/f"review_{WHO}_{ACTION[:6]}.png"))
        print("done; status text found:",sys.argv[4])
    except Exception:
        await fail(page); raise
asyncio.run(run(main))
