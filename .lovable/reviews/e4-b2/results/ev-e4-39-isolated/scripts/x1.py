from lib import *
async def main(b):
    ctx,page=await login(b, 'primaryA'); m=page.locator("main")
    try:
        await page.goto(BASE+"/post-license/new", wait_until="domcontentloaded")
        await expect(m.get_by_text("Select Licence & Service")).to_be_visible()
        await m.locator("#service").click()
        print("services offered:", await page.get_by_role("option").all_inner_texts())
        await page.get_by_role("option", name="Change of Registered Office").click()
        btn=m.get_by_role("button", name="Proceed to Application")
        await expect(btn).to_be_enabled()
        await btn.click()
        t=page.locator("[data-sonner-toast]")
        await expect(t.first).to_be_visible(timeout=15000)
        print("toast:", await t.all_inner_texts())
        await page.screenshot(path="shots/x1_refusal_toast.png")
    except Exception:
        print("FAILED at", page.url); await snap(page, 2500); await page.screenshot(path="shots/failure.png"); raise
asyncio.run(run(main))
