import asyncio
from playwright.async_api import async_playwright, expect
expect.set_options(timeout=20_000)
async def snap(p, n):
    print(f"--- step {n} ---"); print(await p.locator("main").aria_snapshot())
async def main():
    async with async_playwright() as pw:
        b = await pw.chromium.launch(headless=True)
        c = await b.new_context(viewport={"width":1280,"height":1800})
        p = await c.new_page()
        p.on("pageerror", lambda e: print("PAGEERROR:", e))
        try:
            await p.goto("http://localhost:8080/complaints/file", wait_until="domcontentloaded")
            await p.get_by_label("Your full name").fill("Marcia Joseph")
            await p.get_by_label("Your email address (optional)").fill("qa-e3-primary@qa.olras.invalid")
            await p.get_by_role("button", name="Continue").click()
            await expect(p.get_by_text("Step 2 of 7")).to_be_visible()
            await p.get_by_role("textbox", name="Email address", exact=True).fill("qa-e3-primary@qa.olras.invalid")
            await p.get_by_role("button", name="Continue").click()
            await expect(p.get_by_text("Step 3 of 7")).to_be_visible()
            await p.get_by_role("radio", name="I cannot find the business in the list").click()
            await p.get_by_role("textbox", name="Business or person's name").fill("QA-E4 Lending Services")
            await p.get_by_role("button", name="Continue").click()
            await expect(p.get_by_text("Step 4 of 7")).to_be_visible()
            await p.get_by_role("button", name="Continue").click()
            await expect(p.get_by_text("Step 5 of 7")).to_be_visible()
            await p.get_by_role("textbox", name="Short summary of your complaint").fill("QA-E4 charges applied to account without notice")
            await p.get_by_role("textbox", name="Tell us what happened").fill("QA-E4 certification complaint. A monthly service charge was applied to the account in October 2026 without prior written notice.")
            await p.get_by_role("button", name="Continue").click()
            await expect(p.get_by_text("Step 6 of 7")).to_be_visible()
            await p.get_by_role("button", name="Continue").click()
            await expect(p.get_by_text("Step 7 of 7")).to_be_visible()
            await p.get_by_role("checkbox", name="An explanation of what happened").click()
            await p.get_by_role("checkbox", name="I have read how my information will be used.").click()
            await p.get_by_role("checkbox", name="I understand that relevant details of my complaint may be shared").click()
            await p.get_by_role("radio", name="No — please speak to me first").click()
            await p.get_by_role("checkbox", name="I agree with this declaration.").click()
            await p.screenshot(path="7_before_submit.png")
            await p.get_by_role("button", name="Submit complaint").click()
            await expect(p.get_by_text("Complaint reference")).to_be_visible()
            ref = await p.locator("dd.font-mono").first.inner_text()
            print("check ok: complaint filed, reference", ref)
            await p.screenshot(path="8_submitted.png")
            import re
            print((await p.locator("main").aria_snapshot())[:1500])
        except Exception:
            print(await p.locator("main").aria_snapshot()); raise
        await b.close()
asyncio.run(main())
