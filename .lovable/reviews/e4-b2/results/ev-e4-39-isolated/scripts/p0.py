from lib import *
import re
APP=os.environ.get("APP","1ecb3ebd-4d76-4615-b5a1-414cb8fa94a3"); WHO=os.environ.get("WHO","regB"); NAME=os.environ.get("NAME","Vieux Fort Fishermen's Co-operative Credit Union Ltd")
async def main(b):
    ctx,page=await login(b, WHO); page.set_default_timeout(15000)
    m=page.locator("main")
    try:
        await page.goto(BASE+f"/applications/{APP}/continue", wait_until="domcontentloaded")
        await expect(m.get_by_text("Restoring your draft...")).to_have_count(0)
        await expect(m.get_by_role("heading", name="Continue Application")).to_be_visible()
        await m.get_by_role("button", name=re.compile("^(Start|Continue|Edit|Resume)$")).first.click()
        await expect(m.get_by_text("Registered name of the co-operative").first).to_be_visible()
        await m.get_by_text("Registered name of the co-operative").first.locator("xpath=following::input[1]").fill(NAME)
        nums=m.get_by_placeholder("Number"); await expect(nums).to_have_count(6)
        for i,v in enumerate(["310","1240000","365","1515000","420","1830000"]): await nums.nth(i).fill(v)
        async with page.expect_file_chooser() as fc:
            await m.get_by_role("button", name="Choose File").click()
        await (await fc.value).set_files("/tmp/ev39/certified-bye-laws.pdf")
        await expect(m.get_by_text(re.compile("certified-bye-laws", re.I)).first).to_be_visible(timeout=30000)
        await m.get_by_role("button", name="Submit", exact=True).click()
        await expect(m.get_by_text(re.compile("1 / 1 Completed"))).to_be_visible(timeout=30000)
        print("form completed")
        await m.get_by_role("button", name="Continue").last.click()
        await page.wait_for_function("() => /step=(documents|review)/.test(location.href)", timeout=15000)
        if "step=documents" in page.url:
            await snap(page, 1500)
            await m.get_by_role("button", name="Continue to Review").click()
        await page.wait_for_function("() => /step=review/.test(location.href)", timeout=15000)
        await expect(m.get_by_role("checkbox").first).to_be_visible()
        print("at review")
    except Exception:
        print("FAILED at", page.url); await snap(page, 3000); await page.screenshot(path="shots/failure.png"); raise
asyncio.run(run(main))
