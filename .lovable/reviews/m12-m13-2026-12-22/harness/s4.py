import asyncio,sys,re
sys.path.insert(0,'/tmp/browser/m1213')
from lib import *
PLAN=[("Windward Trust Bank Limited","4 - Marginal",None),("Coral Harbour Bank Limited","3 - Fair","new"),("Meridian Commercial Bank Limited","2 - Satisfactory","new")]
EXIST={"Windward Trust Bank Limited":"/prudential/assessments/68155385-337b-41b5-a437-c2cf5dc9e240"}
async def stage_action(page,url,who,ret=False):
    await page.goto(BASE+url,wait_until="domcontentloaded")
    panel=page.get_by_role("tabpanel",name="Current step"); await expect(panel).to_be_visible()
    await expect(panel.get_by_role("button").first).to_be_visible()
    names=[n for n in await panel.get_by_role("button").all_inner_texts()]
    print(who,"buttons:",names, "| stage:", await panel.get_by_role("heading").first.inner_text())
    tb=panel.get_by_placeholder("Record the supervisory reasoning for this decision.")
    if await tb.count(): await tb.fill("Component ratings and rationale are supported by the accepted return figures.")
    target=[n for n in names if n not in ("Resolve",) and bool(re.search("return|revis|reject",n,re.I))==ret][0]
    await panel.get_by_role("button",name=target,exact=True).click()
    await expect(page.get_by_text("Working…")).to_be_hidden(timeout=30000)
    await expect(panel.get_by_role("button",name=target,exact=True)).to_be_hidden(timeout=30000)
    await page.reload(wait_until="domcontentloaded"); panel=page.get_by_role("tabpanel",name="Current step")
    await expect(panel.get_by_role("heading").first).to_be_visible()
    print(who,"did:",target,"-> stage:", await panel.get_by_role("heading").first.inner_text())
URLS={"W":"/prudential/assessments/68155385-337b-41b5-a437-c2cf5dc9e240","C":"/prudential/assessments/67b8919d-6f55-4d3e-a3c7-694a773da44d","M":"/prudential/assessments/9abf04ae-51b0-4950-806f-167c7be43ca0"}
async def main(b):
    steps=sys.argv[1:]  # e.g. ps1:W ps1:C ps2:W
    pages={}
    for st in steps:
        who,k=st.split(":")[:2]; ret=st.endswith(":R")
        if who not in pages: pages[who]=(await login(b,who))[1]
        try: await stage_action(pages[who],URLS[k],who+":"+k,ret)
        except Exception:
            await fail(pages[who],"s4"); raise
asyncio.run(run(main))
