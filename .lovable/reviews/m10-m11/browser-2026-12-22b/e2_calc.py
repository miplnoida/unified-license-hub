from lib import *
async def opt(page,trigger,name):
    await trigger.click()
    lb=page.get_by_role("listbox"); await expect(lb).to_be_visible()
    await lb.get_by_role("option",name=name,exact=True).click()
async def open_cfg(page):
    await page.goto(BASE+"/admin/supervisory-calculation",wait_until="domcontentloaded")
    await page.locator("main").get_by_role("combobox").first.click()
    await page.get_by_role("listbox").get_by_role("option",name=re.compile(r"residual risk determination v2\.0")).click()
    await page.get_by_role("row").filter(has_text="DRAFT").get_by_role("button",name="Open").click()
    await expect(page.get_by_role("tab",name="Materiality")).to_be_visible()
async def main(b):
    ctx,page=await login(b,"amlcfg")
    try:
        await open_cfg(page)
        await page.get_by_role("tab",name="Fact transformation").click()
        tp=page.get_by_role("tabpanel")
        await opt(page,tp.get_by_role("combobox").first,re.compile("^CROSS_BORDER_TRANSFER_SHARE"))
        card=tp.locator("div").filter(has=page.get_by_label("Weight for CROSS_BORDER_TRANSFER_SHARE")).last
        cbs=tp.get_by_role("combobox")
        n=await cbs.count(); print("comboboxes",n,[ (await cbs.nth(i).inner_text()) for i in range(n)])
        # order after the add-select (if still shown): data type, direction, missing, target
        base=n-4
        await opt(page,cbs.nth(base+0),"PERCENTAGE") if (await cbs.nth(base+0).inner_text())!="PERCENTAGE" else None
        await opt(page,cbs.nth(base+1),"HIGHER_IS_HIGHER_RISK")
        await opt(page,cbs.nth(base+2),"NOT_CALCULABLE")
        await page.locator("#period-CROSS_BORDER_TRANSFER_SHARE").click()
        addb=tp.get_by_role("button",name=re.compile("band",re.I)).first
        for i,(band,lo,hi,sc) in enumerate([("LOW","0","5","10"),("HIGH","5","100","80")],1):
            await addb.click()
            await opt(page,tp.get_by_role("combobox").last,band)
            await page.get_by_label(f"Band {i} lower bound for CROSS_BORDER_TRANSFER_SHARE").fill(lo)
            await page.get_by_label(f"Band {i} upper bound for CROSS_BORDER_TRANSFER_SHARE").fill(hi)
            await page.get_by_label(f"Band {i} score for CROSS_BORDER_TRANSFER_SHARE").fill(sc)
        await page.get_by_role("button",name="Save fact transformation policy").click()
        await expect(page.get_by_text("Fact transformation policy saved.")).to_be_visible()
        await page.get_by_role("tab",name="Parameters").click()
        await page.get_by_role("tabpanel").locator("input[type=date]").first.fill("2026-12-22")
        await page.get_by_role("button",name="Save parameters").click()
        await page.locator("#calc-rationale").fill("Scoring set-up carried from version 1.0 with one materiality rule for geographic risk.")
        await page.get_by_role("button",name="Check completeness").click()
        await page.get_by_role("button",name="Submit for approval").click()
        await expect(page.locator("#calc-rationale")).to_have_count(0,timeout=20000)
        print("calc config submitted")
    except Exception:
        await fail(page); raise
    await ctx.close()
    ctx,page=await login(b,"amlhead")
    try:
        await page.goto(BASE+"/admin/supervisory-calculation/approvals",wait_until="domcontentloaded")
        await page.get_by_role("row").filter(has_text="2.0").get_by_role("button",name="Review").first.click()
        await page.locator("#approval-rationale").fill("Reviewed: weights, bands and matrix equal version 1.0; materiality rule and fact bands are complete.")
        await page.get_by_role("button",name="Approve",exact=True).click()
        await expect(page.get_by_role("button",name="Publish")).to_be_visible(timeout=20000)
        await page.locator("#approval-rationale").fill("Published as the scoring set-up of methodology version 2.0.")
        await page.get_by_role("button",name="Publish").click()
        await expect(page.get_by_role("button",name="Publish")).to_have_count(0,timeout=20000)
        print("calc config published")
    except Exception:
        await fail(page); raise
asyncio.run(run(main))
