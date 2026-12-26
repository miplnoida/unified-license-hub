from o1 import *
async def verify(b,ref,name):
    c,p=await login(b,"fin"); m=p.locator("main"); await p.goto(BASE+"/payments",wait_until="domcontentloaded"); await ready(p); row=m.get_by_role("row").filter(has_text=ref); await row.get_by_role("button",name="Row actions").click(); await p.get_by_role("menuitem",name="Verify").click(); d=p.get_by_role("dialog",name="Payment Details")
    async with p.expect_download() as dl: await d.get_by_role("button",name=re.compile("^Download bank")).click()
    print("proof downloaded:",(await dl.value).suggested_filename); await d.get_by_role("button",name="Verify & issue invoice").click(); await p.wait_for_timeout(1500)
    q=p.locator(".swal2-popup,[role=alertdialog]")
    if await q.count(): print("ask:",(await q.first.inner_text())[:200]); await q.first.get_by_role("button").filter(has_text=re.compile("Verify|Confirm|Yes",re.I)).last.click()
    await p.wait_for_function("()=>document.querySelectorAll('[data-sonner-toast]').length>0",timeout=30000); print(await toasts(p)); await p.wait_for_timeout(1500); await shot(p,name)
    print(sql(f"select transaction_ref,status,finance_status,receipt_number,finance_decided_by,(select email from auth.users where id=finance_decided_by) from payments where transaction_ref='{ref}'"))
async def main(b): await verify(b,sys.argv[1],sys.argv[2])
if __name__=="__main__": run(main)
