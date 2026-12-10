from lib import *
import urllib.request, urllib.error
CSD="Co-operatives Supervision Division"; ACB_ID="074dbd46-12dd-43da-9076-8a335d88b9cf"
async def main(b):
    ctx,page=await login(b, 'configadmin', fresh=True)
    try:
        print("landed", page.url)
        await page.evaluate("id => localStorage.setItem('active-regulator-id', id)", ACB_ID)
        await page.goto(BASE+"/admin/fees", wait_until="domcontentloaded")
        bar=page.get_by_test_id("working-regulator-bar")
        await expect(bar.get_by_test_id("working-regulator-fixed")).to_have_text(CSD)
        await expect(bar.get_by_role("combobox")).to_have_count(0)
        await expect(page.locator("main").get_by_text("Co-operative Licence Application Fee").first).to_be_visible()
        stored=await page.evaluate("() => localStorage.getItem('active-regulator-id')")
        print("1 ok: only own regulator offered; remembered other regulator replaced ->", stored)
        assert stored=="22ac9416-074c-458d-a837-40e26a6c9384"
        await page.screenshot(path="shots/w2_configadmin_fees.png")
        await page.goto(BASE+"/admin/forms", wait_until="domcontentloaded")
        await expect(page.get_by_test_id("working-regulator-fixed")).to_have_text(CSD)
        await expect(page.locator("main").get_by_text("Co-operative Licence Application").first).to_be_visible()
        print("2 ok: forms list under own regulator")
        await ctx.storage_state(path=str(STATE/"configadmin.json"))
    except Exception:
        print("FAILED at", page.url); await snap(page, 3000); await page.screenshot(path="shots/failure.png"); raise
    # reviewer: no configuration permission
    ctx2,p2=await login(b,'reviewer')
    await p2.goto(BASE+"/admin/fees", wait_until="domcontentloaded")
    await p2.wait_for_timeout(2500)
    print("reviewer at", p2.url, "| bar count", await p2.get_by_test_id("working-regulator-bar").count(), "| none-note", await p2.get_by_test_id("working-regulator-none").count())
    await p2.screenshot(path="shots/w2_reviewer_fees.png")
asyncio.run(run(main))
