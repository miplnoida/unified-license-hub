from n_lib import *
A=open('r_a3.txt').read().strip()
async def rtab(page):
    await open_wf(page,A); await page.get_by_role("tab",name="Review & decision").click()
    tp=page.get_by_role("tabpanel"); await expect(tp.get_by_text("Loading the governed review record")).to_have_count(0,timeout=30000); return tp
async def main(b):
    ctx,page=await login(b,"amlsup")
    try:
        tp=await rtab(page)
        await tp.get_by_role("textbox",name=re.compile("^Written reason for returning")).fill("Returned so the preparer submits through the governed review form, binding the calculation run.")
        async with page.expect_response(lambda r: "/rpc/supervisory_assessment_" in r.url and r.request.method=="POST" and ("return" in r.url or "transition" in r.url)) as ri:
            await tp.get_by_role("button",name="Return for correction").click()
        r=await ri.value; print("RETURN",r.url.split("/")[-1],r.status,(await r.text())[:300])
        if r.status>=400:
            await page.get_by_role("button",name="Return for revision").click()
            d=page.get_by_role("dialog"); await expect(d).to_be_visible(); print("RETURN DIALOG:",(await d.inner_text()).replace("\n"," | ")[:300])
            await d.get_by_role("textbox").first.fill("Returned so the preparer submits through the governed review form, binding the calculation run.")
            async with page.expect_response(lambda r: "/rpc/supervisory_assessment_" in r.url and r.request.method=="POST") as ri:
                await d.get_by_role("button").filter(has_not_text=re.compile("Cancel|Close")).last.click()
            r=await ri.value; print("RETURN2",r.url.split("/")[-1],r.status,(await r.text())[:300])
    except Exception: await fail(page,"r2a"); raise
    await ctx.close()
    ctx,page=await login(b,"amloff")
    try:
        tp=await rtab(page)
        x=await tp.aria_snapshot(); i=x.find("Canonical server status"); print("STATE:",x[i-200:i+120].replace("\n"," "))
        await tp.get_by_role("textbox",name=re.compile("^Submission rationale")).fill("Working file complete; calculation run recorded after the fact was sourced from the quarterly return.")
        async with page.expect_response(lambda r: "supervisory_assessment_submit_for_review" in r.url) as ri:
            await tp.get_by_role("button",name="Submit for review",exact=True).click()
        r=await ri.value; print("GOVERNED SUBMIT",r.status,(await r.text())[:500])
    except Exception: await fail(page,"r2b"); raise
if __name__=="__main__": asyncio.run(run(main))
