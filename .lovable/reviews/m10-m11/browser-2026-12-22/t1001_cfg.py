from lib import *
FORM="International Banks - Balance Sheet"
async def link(page, code, field_re, expect_refused=False):
    await page.get_by_role("button",name=code,exact=True).click()
    dlg=page.get_by_role("dialog")
    await expect(dlg.get_by_text("Collected from return form")).to_be_visible()
    await dlg.locator("#metric-link-form").click()
    await page.get_by_role("option",name=FORM,exact=True).click()
    await dlg.locator("#metric-link-field").click()
    await page.get_by_role("option",name=field_re).first.click()
    await dlg.get_by_role("button",name="Link field").click()
    if expect_refused:
        await expect(page.get_by_text("Link refused",exact=True).first).to_be_visible()
        t=await page.get_by_text(re.compile("MEASURE_ALREADY_LINKED")).first.inner_text(); print("refused:",t[:160])
    else:
        await expect(dlg.get_by_role("list",name="Linked form fields").get_by_text(FORM)).to_be_visible()
        print("linked",code, await dlg.get_by_role("list",name="Linked form fields").inner_text())
    await dlg.screenshot(path=str(SHOTS/f"cfg_link_{code}_{int(expect_refused)}.png"))
    await dlg.get_by_role("button",name="Cancel").click()
    await expect(dlg).to_be_hidden()
async def main(b):
    ctx,page=await login(b,"admin")
    try:
        await page.goto(BASE+"/admin/regulatory-data-model/reporting",wait_until="domcontentloaded")
        await page.get_by_role("tab",name="Regulatory Metrics").click()
        await expect(page.get_by_role("button",name="TOTAL_EQUITY",exact=True)).to_be_visible()
        await link(page,"TOTAL_EQUITY",re.compile(r"^CAPITAL ACCOUNTS\s+- BS$"))
        await link(page,"TOTAL_ASSETS",re.compile(r"^ASSETS - BS$"))
        await link(page,"TOTAL_ASSETS",re.compile(r"^LIQUID FUNDS$"),expect_refused=True)
        # new calculated measure
        await page.get_by_role("button",name="New metric").click()
        dlg=page.get_by_role("dialog")
        await dlg.get_by_placeholder("CAR_TOTAL").fill("EQUITY_ASSETS_RATIO")
        await dlg.get_by_role("textbox").nth(1).fill("Equity to Assets Ratio")
        await dlg.get_by_placeholder("%").fill("%")
        await dlg.get_by_role("switch").first.click()
        await dlg.locator("#metric-formula").fill("(TOTAL_EQUITY / TOTAL_ASSETS) * 100")
        await dlg.locator("#metric-effective-from").fill("2026-01-01")
        await dlg.screenshot(path=str(SHOTS/"cfg_new_metric.png"))
        await dlg.get_by_role("button",name="Save metric").click()
        await expect(page.get_by_text("Metric saved",exact=True).first).to_be_visible()
        await expect(page.get_by_role("button",name="EQUITY_ASSETS_RATIO",exact=True)).to_be_visible()
        print("measure EQUITY_ASSETS_RATIO saved")
        # assign form to the capital return
        await page.get_by_role("tab",name="Return Definitions").click()
        await page.get_by_role("button",name="Quarterly Capital Adequacy Return",exact=True).click()
        dlg=page.get_by_role("dialog")
        await dlg.get_by_role("button",name="Assign form").click()
        await dlg.get_by_role("combobox").first.click()
        await page.get_by_role("option",name=re.compile("^"+re.escape(FORM)+" — published")).click()
        await dlg.get_by_role("button",name="Save",exact=True).click()
        await expect(page.get_by_text("Form assignment saved",exact=True).first).to_be_visible()
        await expect(dlg.get_by_role("cell",name=FORM).first).to_be_visible()
        await dlg.screenshot(path=str(SHOTS/"cfg_assigned_form.png"))
        print("form assigned to capital return")
    except Exception:
        await fail(page); raise
asyncio.run(run(main))
