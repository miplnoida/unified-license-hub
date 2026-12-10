from lib import *
import re
P=json.loads(os.environ["P"])   # {"key","name","email","contact","upto"}
UPTO=int(P.get("upto",1))
async def pick(page, cb, opt=None, first=False):
    await expect(cb).to_be_enabled()
    await cb.click()
    opts=page.get_by_role("option")
    await expect(opts.first).to_be_visible()
    if opt and await page.get_by_role("option", name=opt, exact=True).count():
        await page.get_by_role("option", name=opt, exact=True).click()
    else:
        txt=await opts.all_inner_texts(); print("  options(first 8):", txt[:8])
        await opts.first.click()
async def main(b):
    ctx=await b.new_context(viewport={"width":1280,"height":1800}); page=await ctx.new_page(); listeners(page, P["key"])
    try:
        await page.goto(BASE+"/register/applicant?journey=FORM_FIRST", wait_until="domcontentloaded")
        await expect(page.get_by_role("heading", name="Pre-Licensee Registration")).to_be_visible()
        await pick(page, page.get_by_role("combobox").filter(has_text="Select sector..."), "Co-operative Financial Institutions")
        await pick(page, page.get_by_role("combobox").filter(has_text="Select sub-sector..."), "Community Co-operatives")
        await pick(page, page.get_by_role("combobox").filter(has_text="Select category..."), "Savings and Credit Co-operative")
        await page.get_by_placeholder("Enter applicant / entity name").fill(P["name"])
        await page.get_by_placeholder("applicant@example.com").fill(P["email"])
        await page.get_by_placeholder("Enter street address").fill("14 Micoud Street")
        await pick(page, page.get_by_role("combobox").filter(has_text="Select Country").first, "Saint Lucia")
        await pick(page, page.get_by_text("State/Parish/Province/Region").first.locator("xpath=following::button[@role='combobox'][1]"), "Castries")
        await pick(page, page.get_by_role("combobox").filter(has_text="Select City/Town"), "Castries")
        await page.get_by_role("heading", name="Physical Address").locator("xpath=preceding::input[1]").fill("LC04 101")
        await page.get_by_role("checkbox", name="Same as Mailing Address").check()
        await page.screenshot(path=f"shots/r3_{P['key']}_step1.png")
        await page.get_by_role("button", name="Next").click()
        await expect(page.get_by_text(re.compile("Step 2 of 6")).first).to_be_visible()
        async def after(label, val):
            await page.locator("label").filter(has_text=re.compile("^"+re.escape(label.rstrip(" *")))).first.locator("xpath=following::input[1]").fill(val)
        fn,ln=P["contact"].split(" ",1)
        await after("First Name *", fn); await after("Last Name *", ln); await after("Email Address *", P["login"])
        await page.get_by_role("combobox", name="Telephone country").click()
        await expect(page.get_by_role("option").first).to_be_visible()
        allo=await page.get_by_role("option").all_inner_texts()
        hit=[o for o in allo if re.search("758|Lucia|LC", o)]
        print("  tel options:", len(allo), hit[:3] or allo[:6])
        await page.get_by_role("option", name=(hit or allo)[0], exact=True).first.click()
        await page.get_by_role("textbox", name="Telephone").fill("75845213" + P["key"][-1].replace("A","60").replace("B","71").replace("C","82"))
        import secrets, string
        cp='/tmp/ev39/creds.json'; creds=json.load(open(cp))
        if P["key"] not in creds:
            creds[P["key"]]={"email":P["login"],"password":"Rg"+"".join(secrets.choice(string.ascii_letters+string.digits) for _ in range(13))+"!4q"}
            json.dump(creds,open(cp,"w"))
        pw=creds[P["key"]]["password"]
        await after("Password *", pw); await after("Confirm Password *", pw)
        print("  password input types:", await page.locator("label").filter(has_text=re.compile("^Password")).first.locator("xpath=following::input[1]").get_attribute("type"), await page.locator("label").filter(has_text=re.compile("^Confirm Password")).first.locator("xpath=following::input[1]").get_attribute("type"))
        await page.get_by_role("button", name="Next").click()
        await expect(page.get_by_text(re.compile("Step 3 of 6")).first).to_be_visible()
        if UPTO==2:
            s=await page.locator("body").aria_snapshot(); i=s.index("Step 3 of 6")
            print("\n".join(l for l in s[i:].splitlines() if "Go to step" not in l)[:3000]); await page.screenshot(path=f"shots/r3_{P['key']}_step3.png"); return
        await page.get_by_role("button", name="Send Verification Code").click()
        await page.wait_for_function("() => document.querySelectorAll('input').length > 0", timeout=20000)
        if UPTO==3:
            s=await page.locator("body").aria_snapshot(); i=s.index("Step 3 of 6")
            print("\n".join(l for l in s[i:].splitlines() if "Go to step" not in l)[:2500]); 
            c=qa_code(P["login"]); print("  code captured:", bool(c), "len", len(c or "")); return
        code=qa_code(P["login"])
        await page.get_by_placeholder("Enter 6-digit code").fill(code)
        await page.get_by_role("button", name="Verify", exact=True).click()
        await expect(page.get_by_text(re.compile("verified", re.I)).first).to_be_visible()
        await page.screenshot(path=f"shots/r3_{P['key']}_verified.png")
        await page.get_by_role("button", name="Next").click()
        await expect(page.get_by_text(re.compile("Step 4 of 6")).first).to_be_visible()
        if UPTO==4:
            s=await page.locator("body").aria_snapshot(); i=s.index("Step 4 of 6")
            print("\n".join(l for l in s[i:].splitlines() if "Go to step" not in l)[:3000]); await page.screenshot(path=f"shots/r3_{P['key']}_step4.png"); return
        async with page.expect_file_chooser() as fc:
            await page.get_by_role("button", name="Choose File").click()
        await (await fc.value).set_files("/tmp/ev39/certificate-of-incorporation.pdf")
        await expect(page.get_by_text("No documents uploaded yet")).to_have_count(0, timeout=30000)
        await page.screenshot(path=f"shots/r3_{P['key']}_docs.png")
        if UPTO==45:
            s=await page.locator("body").aria_snapshot(); i=s.index("Supporting Documents\" [level"); print(s[i:i+1800]); return
        await page.get_by_role("button", name="Next").click()
        await expect(page.get_by_text(re.compile("Step 5 of 6")).first).to_be_visible()
        if UPTO==5:
            s=await page.locator("body").aria_snapshot(); i=s.index("Step 5 of 6")
            print("\n".join(l for l in s[i:].splitlines() if "Go to step" not in l)[:3000]); return
        await page.get_by_role("checkbox", name="I agree to the Terms & Conditions").check()
        await page.get_by_role("checkbox", name="I agree to the Privacy Policy").check()
        await page.get_by_role("button", name="Next").click()
        await expect(page.get_by_text(re.compile("Step 6 of 6")).first).to_be_visible()
        await page.screenshot(path=f"shots/r3_{P['key']}_review.png")
        btns=await page.get_by_role("button").all_inner_texts(); print("  step 6 buttons:", [x.strip() for x in btns if x.strip()][-6:])
        await page.get_by_role("checkbox", name=re.compile("^I have reviewed all the information")).check()
        await page.get_by_role("button", name="Confirm & Proceed").click()
        await page.wait_for_function("() => !location.pathname.startsWith('/register/applicant') || document.querySelector('.swal2-popup,[role=alertdialog]')", timeout=40000)
        if await page.locator(".swal2-popup,[role=alertdialog]").count():
            print("  POPUP:", (await page.locator(".swal2-popup,[role=alertdialog]").first.inner_text())[:300])
            await page.locator(".swal2-confirm, [role=alertdialog] button").last.click()
            await page.wait_for_function("() => !location.pathname.startsWith('/register/applicant')", timeout=40000)
        await expect(page.locator("h1, h2, h3").first).to_be_visible()
        print("  AFTER SUBMIT URL:", page.url)
        s=await page.locator("body").aria_snapshot(); i=s.find("heading"); print(s[i:i+1800])
        await page.screenshot(path=f"shots/r3_{P['key']}_submitted.png")
    except Exception:
        print("FAILED at", page.url)
        s=await page.locator("body").aria_snapshot(); i=s.find("Step "); s=s[i:i+4000]
        for v in [c["password"] for c in json.load(open("/tmp/ev39/creds.json")).values()]: s=s.replace(v,"<hidden>")
        print(s); raise
asyncio.run(run(main))
