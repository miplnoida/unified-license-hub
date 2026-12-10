from lib import *
import re
APP="4411fd39-0086-49c1-957c-07e9cf160364"; STAGE=os.environ.get("STAGE","open")
async def dump(page, n=4000, frm=None):
    s=await page.locator("main").aria_snapshot()
    s="\n".join(l for l in s.splitlines() if "/url:" not in l and l.strip()!="- img" and "listitem" not in l and "link \"" not in l)
    if frm and frm in s: s=s[s.index(frm):]
    print(s[:n])
    t=await page.locator("[data-sonner-toast]").all_inner_texts()
    if t: print("TOASTS:", t)
async def main(b):
    ctx,page=await login(b, "regA")
    try:
        await page.goto(BASE+f"/applications/{APP}/continue", wait_until="domcontentloaded")
        m=page.locator("main")
        st=m.get_by_role("button", name=re.compile("^(Start|Continue|Edit|Resume)$"))
        fld=m.get_by_text("Registered name of the co-operative").first
        await expect(fld.or_(st.first).first).to_be_visible()
        if not await fld.count(): await st.first.click()
        await expect(m.get_by_text("Registered name of the co-operative").first).to_be_visible()
        print("form URL:", page.url.replace(BASE,""))
        if STAGE=="open":
            print((await m.get_by_role("table").aria_snapshot())[:2500]); await page.screenshot(path="shots/j4_form_open.png"); return
        if STAGE=="validate":
            nums=m.get_by_placeholder("Number")
            await expect(nums).to_have_count(6)
            print("check: 3 starter rows (6 number boxes); Add Row buttons:", await m.get_by_role("button", name=re.compile("Add Row", re.I)).count())
            # empty submit
            await m.get_by_role("button", name="Submit", exact=True).click()
            await page.wait_for_function("() => document.querySelector('[data-sonner-toast], [role=alert], .text-destructive')", timeout=10000)
            print("EMPTY SUBMIT -> errors:", [t.strip() for t in await m.locator(".text-destructive, [role=alert]").all_inner_texts() if t.strip() and t.strip()!="*"][:6], "| toasts:", await page.locator("[data-sonner-toast]").all_inner_texts())
            await page.screenshot(path="shots/j4_empty_submit.png")
            await m.get_by_text("Registered name of the co-operative").first.locator("xpath=following::input[1]").fill("Castries Cooperative Credit Union Ltd")
            await nums.nth(0).press_sequentially("abc"); print("letters typed into Members ->", repr(await nums.nth(0).input_value()))
            await nums.nth(0).fill("420"); await nums.nth(1).fill("1850000")
            async with page.expect_file_chooser() as fc:
                await m.get_by_role("button", name="Choose File").click()
            await (await fc.value).set_files("/tmp/ev39/certified-bye-laws.pdf")
            await expect(m.get_by_text(re.compile("certified-bye-laws", re.I)).first).to_be_visible(timeout=30000)
            await m.get_by_role("button", name="Submit", exact=True).click()
            err=m.get_by_text(re.compile("Year 2"))
            await expect(err.filter(has_text=re.compile("Year 3")).last).to_be_visible()
            msgs=[t.strip() for t in await m.locator(".text-destructive, [role=alert]").all_inner_texts() if t.strip() and t.strip()!="*"]
            print("ONLY YEAR 1 -> refused. errors:", msgs[:6], "| toasts:", await page.locator("[data-sonner-toast]").all_inner_texts())
            print("still on form:", "step=filling" in page.url, "| form-complete text present:", await m.get_by_text("1 / 1 Completed").count())
            await page.screenshot(path="shots/j4_only_year1_refused.png")
            await nums.nth(2).fill("510"); await nums.nth(3).fill("2240000")
            await m.get_by_role("button", name="Submit", exact=True).click()
            await expect(m.get_by_text(re.compile("Year 3")).last).to_be_visible()
            print("YEARS 1-2 only -> errors:", [t.strip() for t in await m.locator(".text-destructive, [role=alert]").all_inner_texts() if t.strip() and t.strip()!="*"][:4])
            await nums.nth(4).fill("600"); await nums.nth(5).fill("2710000")
            await page.screenshot(path="shots/j4_all_years.png")
            await m.get_by_role("button", name="Submit", exact=True).click()
            await expect(m.get_by_text(re.compile("1 / 1 Completed"))).to_be_visible(timeout=30000)
            print("ALL THREE YEARS -> form accepted:", page.url.replace(BASE,"")[-60:])
            await page.screenshot(path="shots/j4_form_completed.png")
            await page.reload(wait_until="domcontentloaded")
            await expect(m.get_by_text(re.compile("1 / 1 Completed"))).to_be_visible(timeout=30000)
            print("persisted after reload: 1 / 1 Completed")
            await dump(page, 2500, "Form Completion Progress")
    except Exception:
        print("FAILED at", page.url); await dump(page, 3500); await page.screenshot(path="shots/failure.png"); raise
asyncio.run(run(main))
