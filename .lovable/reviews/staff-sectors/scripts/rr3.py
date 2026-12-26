from lib import *
IDS={k:sql(f"select id from registrations where registration_reference='REG-2026-00000{k[-1]}'") for k in ("r1","r2","r3","r4")}
async def act(page,k,label,remark):
    await page.goto(BASE+"/admin/registration-review/"+IDS[k],wait_until="domcontentloaded"); await ready(page)
    m=page.locator("main"); btn=m.get_by_role("button",name=re.compile("^"+label)); await expect(btn).to_be_visible()
    print(k,label,"without remarks enabled:",await btn.is_enabled())
    await m.get_by_placeholder(re.compile("Required for")).fill(remark); await btn.click()
    d=page.get_by_role("dialog").or_(page.get_by_role("alertdialog")).or_(page.locator(".swal2-popup")); await page.wait_for_timeout(900)
    if await d.count(): await d.first.get_by_role("button").filter(has_text=re.compile("Confirm|Yes|Approve|Return|Submit|Continue")).last.click()
    await page.wait_for_function("()=>document.querySelector('[data-sonner-toast]')",timeout=30000); print("toast:",await toasts(page)); await page.wait_for_timeout(1500); print(k,"status:",sql(f"select status from registrations where id='{IDS[k]}'"))
async def main(b):
    ctx,page=await login(b,"admin")
    st=sql(f"select status from registrations where id='{IDS['r1']}'")
    if st=="pending_review": await act(page,"r1","Return for Correction","Please correct the street number in the mailing address."); await shot(page,"T03-01-A-returned")
    c2,p2=await login(b,"h.marquis@qa.olras.invalid"); print("applicant lands on",p2.url); await p2.wait_for_timeout(3000); print(p2.url); await ctl(p2); print((await p2.locator("body").inner_text())[:1500]); await shot(p2,"look")
if __name__=="__main__": run(main)
