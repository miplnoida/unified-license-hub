from lib import *
async def pick(page, dlg, label, opt):
    f=dlg.locator("div.space-y-1\\.5").filter(has=page.get_by_text(label,exact=True)).get_by_role("combobox")
    if await f.is_disabled(): print(label,"fixed:",await f.inner_text()); return
    await f.click(); 
    o=page.get_by_role("option",name=opt).first
    await o.click()
async def main(b):
    ctx,page=await login(b,"inst1")
    try:
        await page.goto(BASE+"/entity/returns",wait_until="domcontentloaded")
        await page.get_by_role("button",name=re.compile("New Return")).first.click()
        dlg=page.get_by_role("dialog")
        await expect(dlg.get_by_text("Sector",exact=True)).to_be_visible()
        await pick(page,dlg,"Sector",re.compile("."))
        await pick(page,dlg,"Reporting year","2026")
        await pick(page,dlg,"Return type","Quarterly Capital Adequacy Return")
        await pick(page,dlg,"Quarter",re.compile("^Q4"))
        await dlg.screenshot(path=str(SHOTS/"f1_dialog.png"))
        print((await dlg.inner_text())[-400:])
        await dlg.get_by_role("button",name=re.compile("Start Return|Continue Return|View Return|Resume")).click()
        await expect(page).to_have_url(re.compile(r"/entity/returns/filings/"),timeout=30000)
        print("filing url",page.url)
        open("r_filing.txt","w").write(page.url)
        await expect(page.get_by_text("International Banks - Balance Sheet").first).to_be_visible()
        await page.screenshot(path=str(SHOTS/"f1_workspace.png"))
        print((await page.locator("main").aria_snapshot())[:5000])
    except Exception:
        await fail(page); raise
asyncio.run(run(main))
