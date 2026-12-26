from o1 import *
from reg import mail
async def main(b):
    c,p=await login(b,mail("r1")); m=p.locator("main"); await p.goto(BASE+f"/applications/{APP[4]}/continue",wait_until="domcontentloaded"); await ready(p); await expect(m.get_by_role("heading",name="Continue Application")).to_be_visible(); await p.wait_for_timeout(2000)
    st=lambda: (re.search("step=(\\w+)",p.url) or [0,"?"])[1]
    print("at",st())
    if st()=="forms": await m.get_by_role("button",name="Continue",exact=True).last.click(); await p.wait_for_function("()=>/step=(documents|review)/.test(location.href)"); await p.wait_for_timeout(1000)
    if st()=="documents": await m.get_by_role("button",name=re.compile("Continue to Review")).click(); await p.wait_for_function("()=>/step=review/.test(location.href)"); await p.wait_for_timeout(1000)
    if st()=="review":
        await shot(p,"T04-03-A-review-corrected"); cb=m.get_by_role("checkbox",name=re.compile("^I have reviewed")); 
        if await cb.count() and not await cb.is_checked(): await cb.check()
        tc=m.get_by_role("checkbox",name=re.compile("agree to the"))
        if await tc.count() and not await tc.is_checked(): await tc.check()
        print("declaration asked again after the change:",await cb.count()); await m.get_by_role("button",name=re.compile("Confirm & Proceed|Continue to")).last.click(); await p.wait_for_function("()=>/step=payment/.test(location.href)")
    await expect(m.get_by_role("heading",name="Submit Application")).to_be_visible(); await p.wait_for_timeout(1500); await shot(p,"T04-03-A-resubmit-page"); print("pay buttons:",await m.get_by_role("button",name=re.compile("^Pay")).count())
    await m.get_by_role("button",name="Submit Application").click(); await p.wait_for_timeout(2000); d=p.get_by_role("dialog",name="Review Application")
    if await d.count(): await d.get_by_role("button",name="Submit Application").click()
    await p.wait_for_function("()=>location.pathname==='/applications'||document.querySelector('[data-sonner-toast]')",timeout=60000); await p.wait_for_timeout(2500); print("after:",p.url,await toasts(p)); await shot(p,"T04-03-A-resubmitted")
    print(sql(f"select a.application_number,a.status,i.status,s.name,(select count(*) from payments where application_id=a.id),(select count(*) from application_form_versions where application_id=a.id) from applications a join workflow_instances i on i.entity_id=a.id left join approval_steps s on s.id=i.current_step_id where a.id='{APP[4]}'"))
run(main)
