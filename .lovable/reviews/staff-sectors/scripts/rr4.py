from rr3 import *
from reg import code, mail
async def main(b):
    ctx,page=await login(b,"admin")
    if sql(f"select status from registrations where id='{IDS['r1']}'")=="resubmission_required":
        c2,p=await login(b,mail("r1")); await p.goto(BASE+f"/registration/update/{IDS['r1']}",wait_until="domcontentloaded"); f=p.get_by_placeholder("Enter street address"); await expect(f).to_have_value("14 Micoud Street"); await f.fill("41 Micoud Street")
        nx=p.get_by_role("button",name="Next",exact=True)
        await nx.click(); await expect(p.get_by_text(re.compile("Step 2 of 5")).first).to_be_visible(); await p.wait_for_timeout(1500); print("step2 boxes:",[ (await x.get_attribute("aria-label") or await x.get_attribute("type")) for x in await p.locator("input").all()][:9]); await nx.click()
        await expect(p.get_by_text(re.compile("Step 3 of 5")).first).to_be_visible()
        if await p.get_by_role("button",name="Send Verification Code").count():
            await p.get_by_role("button",name="Send Verification Code").click(); await expect(p.get_by_placeholder("Enter 6-digit code")).to_be_visible(); await p.wait_for_timeout(800); await p.get_by_placeholder("Enter 6-digit code").fill(code(mail("r1"))); await p.get_by_role("button",name="Verify",exact=True).click(); await expect(p.get_by_text(re.compile("verified",re.I)).first).to_be_visible()
        await nx.click(); await expect(p.get_by_text(re.compile("Step 4 of 5")).first).to_be_visible(); await nx.click(); await expect(p.get_by_text(re.compile("Step 5 of 5")).first).to_be_visible()
        await p.get_by_role("checkbox",name=re.compile("^I have reviewed")).check(); tc=p.get_by_role("checkbox",name=re.compile("agree to the")); 
        if await tc.count(): await tc.check()
        await p.get_by_role("button",name=re.compile("Confirm & Proceed|Resubmit|Submit")).last.click(); await p.wait_for_function("()=>!/registration\\/update|update-registration/.test(location.pathname)||document.querySelector('[data-sonner-toast]')",timeout=40000); await p.wait_for_timeout(2500); print("resubmitted:",p.url,await toasts(p),sql(f"select status,mailing_address->>'street' from registrations where id='{IDS['r1']}'")); await shot(p,"T03-01-A-resubmitted")
    for k in ("r1","r2","r3"):
        if sql(f"select status from registrations where id='{IDS[k]}'")!="approved": await act(page,k,"Approve","Registration details verified against the certificate of incorporation."); await shot(page,"T03-01-"+k+"-approved")
if __name__=="__main__": run(main)
