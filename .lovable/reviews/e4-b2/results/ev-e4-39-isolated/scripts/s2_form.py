from lib import *
import re
SEC="Co-operative Financial Institutions"
STOP=os.environ.get("STOP","")
async def main(b):
    ctx,page=await login(b, 'superadmin')
    try:
        await page.goto(BASE+"/admin/forms/create", wait_until="domcontentloaded")
        main_=page.locator("main")
        await main_.get_by_role("combobox").filter(has_text="Select sector").click()
        await page.get_by_role("option", name=SEC, exact=True).click()
        await main_.get_by_placeholder("Enter form name").fill("Co-operative Licence Application")
        await main_.get_by_placeholder("Brief form description").fill("Application for a licence to operate a savings and credit co-operative")
        await main_.get_by_role("button", name="Add First Section").click()
        await main_.get_by_role("combobox").filter(has_text="Select sub-sector").click()
        await page.get_by_role("option", name="Community Co-operatives", exact=True).click()
        cb=main_.get_by_role("combobox").filter(has_text="Select category")
        if await cb.count():
            await cb.click(); await page.get_by_role("option", name="Savings and Credit Co-operative", exact=True).click()
        await main_.get_by_text("Text Input", exact=True).click()
        async def setlabel(text, required=True):
            inp=main_.get_by_text("Label", exact=True).locator("xpath=following::input[1]")
            await inp.fill(text)
            if required:
                sw=main_.get_by_text("Required", exact=True).locator("xpath=following::button[@role='switch'][1]")
                await sw.click(); await expect(sw).to_have_attribute("aria-checked","true")
        await setlabel("Registered name of the co-operative")
        await main_.get_by_text("Table / Grid", exact=True).click()
        await expect(main_.get_by_text("Editing: Table / Grid")).to_be_visible()
        await setlabel("Three-year financial projections (XCD)")
        existing=await main_.get_by_placeholder("Column label").count()
        print("default columns:", existing)
        cols=[("Year","Select"),("Members","Number"),("Total assets","Number")]
        for i,(lab,typ) in enumerate(cols):
            if i>=existing:
                await main_.get_by_role("button", name="Add Column").click()
            inp=main_.get_by_placeholder("Column label").nth(i)
            await inp.fill(lab)
            cb=inp.locator("xpath=following::button[@role='combobox'][1]")
            await cb.click(); await page.get_by_role("option", name=typ, exact=True).click()
            if typ=="Select":
                ta=main_.get_by_text("Options (one per line)").locator("xpath=following::textarea[1]")
                await ta.fill("Year 1\nYear 2\nYear 3")
        n=await main_.get_by_placeholder("Column label").count()
        print("columns now:", n)
        await main_.get_by_text("File Upload", exact=True).click()
        await expect(main_.get_by_text("Editing: File Upload")).to_be_visible()
        await setlabel("Certified copy of the bye-laws")
        await page.screenshot(path="shots/s2_builder.png")
        if STOP=="1":
            await snap(main_, 9000); return
        await main_.get_by_role("button", name="Save Form").click()
        await expect(page.get_by_text(re.compile("Form saved as Draft"))).to_be_visible()
        print("saved; url", page.url)
        await page.screenshot(path="shots/s2_saved.png")
    except Exception:
        print("FAILED at", page.url); await snap(page, 6000); await page.screenshot(path="shots/failure.png"); raise
asyncio.run(run(main))
