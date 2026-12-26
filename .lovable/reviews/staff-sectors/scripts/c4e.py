from o1 import *
from reg import mail
async def main(b):
    c,p=await login(b,mail("r1")); m=p.locator("main"); await p.goto(BASE+f"/applications/{APP[4]}/continue",wait_until="domcontentloaded"); await ready(p); await expect(m.get_by_role("heading",name="Continue Application")).to_be_visible(); await p.wait_for_timeout(1500)
    s2=m.get_by_role("button",name="Go to step 2: Required Forms")
    if await s2.is_enabled(): await s2.click(); await p.wait_for_timeout(1500)
    if not await m.get_by_text("Filling: ").count(): await m.get_by_role("button",name="Continue",exact=True).first.click(); await expect(m.get_by_text("Filling: ")).to_be_visible(); await p.wait_for_timeout(1500)
    f=m.locator("input:visible").first; print("inputs",await m.locator("input:visible").count(),"was",await f.input_value()); await f.fill("Piton Commercial Bank Limited"); await shot(p,"T04-03-A-corrected"); await ctl(p)
    await m.get_by_role("button",name="Submit",exact=True).click(); await p.wait_for_timeout(1500)
    d=p.locator(".swal2-popup,[role=alertdialog],[role=dialog]")
    if await d.count(): print("ask:",(await d.first.inner_text())[:200]); await d.first.get_by_role("button").last.click()
    await p.wait_for_timeout(3000); print(p.url,await toasts(p)); await ctl(p)
    from j2 import one
    print(sql(f"select data->'forms_data' from applications where id='{APP[4]}'")[:300] )
run(main)
