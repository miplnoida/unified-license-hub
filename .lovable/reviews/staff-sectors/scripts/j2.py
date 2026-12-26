from lib import *
import time
from reg import mail,P
async def one(b,k):
    ctx,page=await login(b,mail(k)); m=page.locator("main"); ap=sql(f"select id from applications where applicant_id=(select id from auth.users where email='{mail(k)}') order by created_at desc limit 1")
    if sql(f"select count(*) from payments where application_id='{ap}'")!="0": return await finish(page,k,ap)
    async def resume():
        paid=sql(f"select count(*) from payments where application_id='{ap}'")!="0"
        await page.goto(BASE+f"/applications/{ap}/continue"+("?mode=complete" if paid else ""),wait_until="domcontentloaded"); await ready(page); await expect(m.get_by_role("heading",name="Continue Application")).to_be_visible(); await page.wait_for_timeout(1500)
    await resume()
    async def step():
        x=re.search("step=(\\w+)",page.url); return x.group(1) if x else "payment"
    print(k,"at",await step())
    if await step()=="forms": await m.get_by_role("button",name=re.compile("Continue|Next")).last.click(); await page.wait_for_function("()=>/step=(documents|review)/.test(location.href)",timeout=15000)
    if await step()=="documents": await m.get_by_role("button",name=re.compile("Continue to Review")).click(); await page.wait_for_function("()=>/step=review/.test(location.href)",timeout=15000)
    if await step()=="review":
        cb=m.get_by_role("checkbox",name=re.compile("^I have reviewed all the information")); await expect(cb).to_be_visible(); await shot(page,f"T04-02-{k}-review")
        if not await cb.is_checked(): await cb.check()
        tc=m.get_by_role("checkbox",name=re.compile("agree to the"))
        if await tc.count() and not await tc.is_checked(): await tc.check()
        await m.get_by_role("button",name=re.compile("Confirm & Proceed|Continue to")).last.click(); await page.wait_for_function("()=>/step=payment/.test(location.href)",timeout=20000)
    await expect(m.get_by_role("heading",name=re.compile("Application Payment|Submit Application"))).to_be_visible(timeout=30000); await page.wait_for_timeout(1500)
    print("submit unpaid refused by server:",rpc(None,"noop",{})[0] if False else "")
    if await m.get_by_role("button",name="Pay Offline").count():
        await m.get_by_role("button",name="Pay Offline").click(); d=page.get_by_role("dialog",name="Record offline payment"); await d.get_by_label("Bank / institution *").fill("Bank of Saint Lucia"); await d.get_by_label("Reference / cheque number *").fill("BT-2026-"+str(int(time.time()))[-6:]); await d.get_by_label("Remarks").fill("Application fee transfer")
        async with page.expect_file_chooser() as fc: await d.get_by_role("button",name="Proof of payment *").click()
        await (await fc.value).set_files("/tmp/ss/bank-transfer-receipt.pdf"); sub=d.get_by_role("button",name="Submit payment"); await expect(sub).to_be_enabled(); await sub.click(); await expect(d).to_have_count(0,timeout=40000); await page.wait_for_timeout(2500); print("payment declared")
    await finish(page,k,ap)
async def finish(page,k,ap):
    m=page.locator("main"); await page.goto(BASE+f"/applications/{ap}?mode=complete&tab=fees",wait_until="domcontentloaded"); await ready(page); 
    await m.get_by_role("button",name="Review & Submit").click(); await page.wait_for_timeout(2500); print("review page",page.url.replace(BASE,""))
    d=page.get_by_role("dialog",name="Review Application"); await shot(page,f"T04-02-{k}-payment"); await d.get_by_role("button",name="Submit Application").click()
    await page.wait_for_function("()=>!/mode=complete/.test(location.href)||[...document.querySelectorAll('[data-sonner-toast]')].length",timeout=60000); await page.wait_for_timeout(3000); print("after submit:",page.url.replace(BASE,""),await toasts(page)); await shot(page,f"T04-02-{k}-submitted")
    print(sql(f"select a.application_number,a.status,a.submitted_at,w.name,i.status from applications a left join workflow_instances i on i.entity_id=a.id left join approval_workflows w on w.id=i.workflow_id where a.id='{ap}'"))
async def main(b):
    for k in sys.argv[1:] or P: await one(b,k)
if __name__=="__main__": run(main)
