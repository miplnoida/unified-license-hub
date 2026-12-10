from lib import *
import re
async def main(b):
    ctx,page=await login(b, os.environ.get('WHO','regA'))
        print('landing after sign-in:', page.url)
    try:
        await page.goto(BASE+"/applications/new", wait_until="domcontentloaded")
        await expect(page.locator("main h1, main h2").first).to_be_visible()
        await page.wait_for_function("() => !document.body.innerText.includes('Loading')", timeout=15000)
        m=page.locator("main")
        for lab,opt in [("#sector","Co-operative Financial Institutions"),("#subsector","Community Co-operatives"),("#category","Savings and Credit Co-operative")]:
            cb=m.locator(lab)
            await expect(cb).to_be_enabled()
            await cb.click()
            if lab=="#sector": print("sectors offered:", len(await page.get_by_role("option").all_inner_texts()))
            await page.get_by_role("option", name=opt, exact=True).click()
        await page.screenshot(path="shots/j1_select.png")
        await m.get_by_role("button", name="Proceed to Forms").click()
        await expect(m.get_by_text(re.compile("Step 2 of 5"))).to_be_visible()
        await page.wait_for_function("() => !document.body.innerText.includes('Loading')", timeout=15000)
        print("URL", page.url)
        await snap(page, 5000)
        await page.screenshot(path="shots/j1_forms.png")
    except Exception:
        print("FAILED at", page.url); await snap(page, 4000); await page.screenshot(path="shots/failure.png"); raise
asyncio.run(run(main))
