from n_lib import *
import sys
A=open(sys.argv[1]).read().strip()
async def main(b):
    ctx,page=await login(b,"amloff")
    try:
        await open_wf(page,A)
        await page.get_by_role("tab",name="Calculation").click()
        tp=page.get_by_role("tabpanel")
        async with page.expect_response(lambda r: "supervisory_assessment_calculat" in r.url and r.request.method=="POST") as ri:
            await tp.get_by_role("button",name="Recalculate").click()
        r=await ri.value; print("calc",r.status,(await r.text())[:600])
        await expect(tp.get_by_text("Never calculated")).to_have_count(0,timeout=20000)
        print((await tp.aria_snapshot())[:4500])
        await page.screenshot(path=str(SHOTS/("n2_calc_"+A[:6]+".png")))
        sb=page.get_by_role("button",name="Submit for supervisory review")
        print("submit enabled:",await sb.is_enabled())
        if await sb.is_enabled():
            await sb.click(); d=page.get_by_role("dialog"); await expect(d).to_be_visible(); print((await d.aria_snapshot())[:3000])
    except Exception: await fail(page,"n2"); raise
asyncio.run(run(main))
