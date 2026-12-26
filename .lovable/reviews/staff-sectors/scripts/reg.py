from lib import *
P={"r1":("Piton Commercial Bank Ltd","Helena Marquis","Banking","Commercial Banking","Commercial Bank Licence"),
"r2":("Soufriere Merchant Bank Ltd","Joseph Alcide","Banking","Commercial Banking","Commercial Bank Licence"),
"r3":("Rodney Bay Developments Ltd","Camille Destang","Real Estate","Property Development","Residential Developer Licence"),
"r4":("Laborie Savings Bank Ltd","Denise Philbert","Banking","Commercial Banking","Commercial Bank Licence")}
def mail(k): return {"r1":"h.marquis","r2":"j.alcide","r3":"c.destang","r4":"d.philbert"}[k]+"@qa.olras.invalid"
def code(email):
    import time
    for _ in range(12):
        s,r=rpc("admin","qa_registration_otp_read",{"_email":email})
        if s==200 and r: return r[0]["code"]
        time.sleep(1)
    raise RuntimeError(f"no code {s} {r}")
async def one(b,k):
    name,person,sec,sub,cat=P[k]
    ctx=await b.new_context(viewport={"width":1280,"height":1800}); page=await ctx.new_page(); listeners(page,k)
    async def pick(cb,opt): await expect(cb).to_be_enabled(); await cb.click(); await page.get_by_role("option",name=opt,exact=True).click()
    await page.goto(BASE+"/register/applicant?journey=FORM_FIRST",wait_until="domcontentloaded"); await expect(page.get_by_role("heading",name="Pre-Licensee Registration")).to_be_visible()
    for ph,o in (("Select sector...",sec),("Select sub-sector...",sub),("Select category...",cat)): await pick(page.get_by_role("combobox").filter(has_text=ph),o)
    await page.get_by_role("button",name="Next").click(); await page.wait_for_timeout(500); print(k,"empty Next refused:",[t for t in await page.locator(".text-destructive").all_inner_texts() if len(t)>2][:3]); await page.reload(wait_until="domcontentloaded")
    for ph,o in (("Select sector...",sec),("Select sub-sector...",sub),("Select category...",cat)): await pick(page.get_by_role("combobox").filter(has_text=ph),o)
    await page.get_by_placeholder("Enter applicant / entity name").fill(name); await page.get_by_placeholder("applicant@example.com").fill(mail(k)); await page.get_by_placeholder("Enter street address").fill("14 Micoud Street")
    await pick(page.get_by_role("combobox").filter(has_text="Select Country").first,"Saint Lucia")
    await pick(page.get_by_text("State/Parish/Province/Region").first.locator("xpath=following::button[@role='combobox'][1]"),"Castries"); await pick(page.get_by_role("combobox").filter(has_text="Select City/Town"),"Castries")
    await page.get_by_role("heading",name="Physical Address").locator("xpath=preceding::input[1]").fill("LC04 101"); await page.get_by_role("checkbox",name="Same as Mailing Address").check()
    await page.get_by_role("button",name="Next").click(); await expect(page.get_by_text(re.compile("Step 2 of 5")).first).to_be_visible()
    async def after(l,v): await page.locator("label").filter(has_text=re.compile("^"+re.escape(l))).first.locator("xpath=following::input[1]").fill(v)
    fn,ln=person.split(" ",1); await after("First Name",fn); await after("Last Name",ln); await after("Email Address",mail(k))
    await page.get_by_role("combobox",name="Telephone country").click(); await expect(page.get_by_role("option").first).to_be_visible(); allo=await page.get_by_role("option").all_inner_texts(); hit=[o for o in allo if re.search("758|Lucia",o)]
    await page.get_by_role("option",name=(hit or allo)[0],exact=True).first.click(); await page.get_by_role("textbox",name="Telephone").fill("758452136"+k[-1])
    await after("Password",PW); await after("Confirm Password",PW); await expect(page.get_by_text("This email address is available.")).to_be_visible(); await page.wait_for_timeout(1200)
    await page.get_by_role("button",name="Next").click(); await expect(page.get_by_text(re.compile("Step 3 of 5")).first).to_be_visible()
    await page.get_by_role("button",name="Send Verification Code").click(); await expect(page.get_by_placeholder("Enter 6-digit code")).to_be_visible()
    await page.get_by_placeholder("Enter 6-digit code").fill(code(mail(k))); await page.get_by_role("button",name="Verify",exact=True).click(); await expect(page.get_by_text(re.compile("verified",re.I)).first).to_be_visible()
    await page.get_by_role("button",name="Next").click(); await expect(page.get_by_text(re.compile("Step 4 of 5")).first).to_be_visible()
    async with page.expect_file_chooser() as fc: await page.get_by_role("button",name="Choose File").click()
    await (await fc.value).set_files("/tmp/ss/certificate-of-incorporation.pdf"); await expect(page.get_by_text("No documents uploaded yet")).to_have_count(0,timeout=30000)
    await page.get_by_role("button",name="Next").click(); await expect(page.get_by_text(re.compile("Step 5 of 5")).first).to_be_visible()
    await shot(page,f"T03-01-{k}-review")
    await page.get_by_role("checkbox",name=re.compile("^I have reviewed all the information")).check(); tc=page.get_by_role("checkbox",name=re.compile("agree to the")); await expect(tc).to_be_enabled(); await tc.check(); await page.get_by_role("button",name="Confirm & Proceed").click()
    await expect(page.get_by_text(re.compile("REG-\\d{4}-\\d+")).first).to_be_visible(timeout=60000); await shot(page,f"T03-01-{k}-done")
    print(k,"registered:",re.findall("REG-\\d{4}-\\d+",await page.locator("body").inner_text())[0])
async def main(b):
    await login(b,"admin")
    for k in sys.argv[1:] or P: await one(b,k)
if __name__=="__main__": run(main)
