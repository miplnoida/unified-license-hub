from lib import *
IDS={k:sql(f"select id from registrations where registration_reference='REG-2026-00000{k[-1]}'") for k in ("r1","r2","r3")}
async def act(page,k,label,remark):
    await page.goto(BASE+"/admin/registration-review/"+IDS[k],wait_until="domcontentloaded"); await ready(page)
    btn=page.get_by_role("button",name=label,exact=True).last; await expect(btn).to_be_visible()
    rm=page.locator("main").get_by_role("textbox").last
    # remarks are mandatory: refuse without
    await btn.click(); d=page.get_by_role("dialog").or_(page.get_by_role("alertdialog")).or_(page.locator(".swal2-popup")); await page.wait_for_timeout(1000)
    if await d.count(): print("dialog:",(await d.first.inner_text())[:300].replace("\n"," | "))
    print("toasts:",await toasts(page)); await ctl(page,d.first if await d.count() else None)
async def main(b):
    ctx,page=await login(b,"admin"); await act(page,"r1","Return for Correction","")
run(main)
