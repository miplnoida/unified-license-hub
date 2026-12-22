from lib import *
FID=open("r_filing.txt").read().strip().split("/")[-1]
async def main(b):
    for who in ["pa1","inst1"]:
        ctx,page=await login(b,who)
        try:
            await page.goto(BASE+("/returns/filings/" if who!="inst1" else "/entity/returns/filings/")+FID,wait_until="domcontentloaded")
            await expect(page.get_by_role("heading",level=1)).to_be_visible()
            await page.reload(wait_until="domcontentloaded")
            await expect(page.get_by_role("heading",level=1)).to_be_visible()
            if who!="inst1":
                await page.get_by_role("tab",name=re.compile("^Metrics")).click()
                p=page.get_by_role("tabpanel")
                await expect(p.get_by_text("Equity to Assets Ratio").first).to_be_visible()
                print(who,"metrics:",(await p.inner_text()).replace("\n"," | ")[:900])
                await p.screenshot(path=str(SHOTS/"read_metrics_pa1.png"))
                await page.get_by_role("tab",name=re.compile("^Versions")).click()
                print(who,"versions:",(await page.get_by_role("tabpanel").inner_text()).replace("\n"," | ")[:500])
            else:
                await expect(page.get_by_text("Accepted").first).to_be_visible()
                print("inst1 sees Accepted; edit buttons:",await page.get_by_role("button",name="Submit return").count(), await page.get_by_role("button",name="Mark form complete").count())
                await page.screenshot(path=str(SHOTS/"read_inst1.png"))
        except Exception:
            await fail(page); raise
        await ctx.close()
asyncio.run(run(main))
