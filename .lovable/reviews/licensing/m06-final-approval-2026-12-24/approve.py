import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from h import *
S=Path(__file__).parent/"screenshots"; S.mkdir(exist_ok=True)
A="4d72c665-fc0b-4c1c-8d38-8aac6c103f94"
async def submit(b):
    ctx,page=await login(b,"qa-m04-primary@qa.olras.invalid"); m=page.locator("main")
    try:
        await page.goto(BASE+f"/post-licensee/applications/{A}/forms",wait_until="domcontentloaded")
        rv=m.get_by_role("button",name="Review Application"); sb=m.get_by_role("button",name="Submit Application")
        await expect(rv.or_(sb)).to_be_visible(timeout=40000)
        if await rv.count(): await rv.click()
        await expect(m.get_by_text("No payment is required for this application.")).to_be_visible(); await expect(sb).to_be_enabled()
        await page.screenshot(path=str(S/"before_submit.png")); await sb.click()
        await expect(page).to_have_url(re.compile(r"/applications(\?|$|/?$)"),timeout=40000); print("SUBMITTED ->",page.url)
    except Exception: await fail(page,S,"submit"); raise
    await ctx.close()
async def decide(b,who,tag,remark):
    ctx,page=await login(b,who); m=page.locator("main")
    try:
        await page.goto(BASE+f"/applications/{A}",wait_until="domcontentloaded")
        ap=page.get_by_role("button",name=re.compile("^Approve"))
        if not await ap.count():
            t=page.get_by_role("tab",name=re.compile("Workflow|Approval|Review"))
            await expect(ap.or_(t.first)).to_be_visible(timeout=40000)
            if not await ap.count(): await t.first.click()
        await expect(ap).to_be_visible(timeout=30000)
        await page.get_by_placeholder(re.compile("^Required for")).fill(remark); await ap.scroll_into_view_if_needed()
        await page.screenshot(path=str(S/f"{tag}_ready.png")); await ap.click()
        d=page.get_by_role("dialog"); await expect(d).to_be_visible()
        go=d.get_by_role("button",name=re.compile("Confirm|Send|Approve|Proceed")).last
        async with page.expect_response(lambda r:"perform-workflow-action" in r.url and r.request.method=="POST",timeout=60000) as ri: await go.click()
        r=await ri.value; print(tag,r.status,(await r.text())[:500])
        await expect(d).to_have_count(0,timeout=30000); await page.screenshot(path=str(S/f"{tag}_done.png"))
    except Exception: await fail(page,S,tag); raise
    await ctx.close()
async def go(b):
    if "submit" in sys.argv: await submit(b)
    if "l1" in sys.argv: await decide(b,"licensing_officer","l1","Reviewed. The proposed change and the reason are complete.")
    if "l2" in sys.argv: await decide(b,"licensing_supervisor","l2","Approved. Small business credit may be offered under the existing licence.")
asyncio.run(run(go))
