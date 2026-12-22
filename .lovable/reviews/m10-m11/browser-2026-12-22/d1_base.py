from asmt import *
async def main(b):
    ctx,page=await login(b,"amloff")
    try:
        await open_pick(page)
        r=page.get_by_test_id("aml-perimeter-refusal"); await expect(r).to_be_visible(); print("OFFICER REFUSED:",(await r.inner_text())[:200])
        await expect(page.get_by_test_id("aml-perimeter-record")).to_have_count(0)
    except Exception:
        await fail(page); raise
    await ctx.close()
    ctx,page=await login(b,"amlsup")
    try:
        await page.goto(BASE+"/supervision/aml/entities",wait_until="domcontentloaded")
        row=page.get_by_role("row").filter(has_text=ENT).first
        await expect(row).to_be_visible()
        await row.get_by_role("button",name="Applicability").click()
        rec=page.get_by_test_id("aml-perimeter-record"); await expect(rec).to_be_visible()
        await rec.locator("#aml-perimeter-basis").fill("Licensed merchant bank carrying on relevant financial business; AML/CFT supervision applies under the FSRA's supervisory mandate.")
        await rec.get_by_role("button",name="Record as applicable").click()
        await expect(page.get_by_test_id("aml-perimeter-record")).to_have_count(0,timeout=20000)
        print("STATE:",await page.get_by_test_id("aml-applicability-state").inner_text())
        print("applicability recorded by supervisor")
    except Exception:
        await fail(page); raise
    await ctx.close()
    ctx,page=await login(b,"amloff")
    try:
        aid=await create(page); open("r_a1.txt","w").write(aid); print("A1",aid)
        await page.screenshot(path=str(SHOTS/"d1_a1.png"))
    except Exception:
        await fail(page); raise
asyncio.run(run(main))
