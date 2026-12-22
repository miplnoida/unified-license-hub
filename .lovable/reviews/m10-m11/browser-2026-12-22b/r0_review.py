from q1_fact import sect
from n_lib import *
import sys
A=open('r_a3.txt').read().strip(); WHO=sys.argv[1]
async def main(b):
    ctx,page=await login(b,WHO)
    try:
        tp=await open_wf(page,A)
        print("FACTS seen by",WHO,":",(await sect(tp))[:520].replace("\n"," "))
        x=await page.locator("main").aria_snapshot(); i=x.find("Supervisory actions"); j=x.find("tablist"); print("HEADER:",x[i:j][:2500])
        await page.get_by_role("tab",name="Review & decision").click()
        tp=page.get_by_role("tabpanel"); await expect(tp.get_by_text("Loading the governed review record")).to_have_count(0,timeout=30000)
        print("REVIEW TAB:\n",(await tp.aria_snapshot())[5600:11000])
    except Exception: await fail(page,"r0"); raise
asyncio.run(run(main))
