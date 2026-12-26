import api
from r10 import *
async def main(b):
    _,p=await login(b,"m-institution-c"); await p.goto(BASE+F); await settle(p); m=p.locator("main")
    await m.get_by_role("button",name="Review & submit").first.click(); await p.wait_for_timeout(1500); cb=m.get_by_role("checkbox").last; await expect(cb).to_be_visible(); await cb.scroll_into_view_if_needed(); await shot(p,"T09-03-B-declaration")
    s=m.get_by_role("button",name=re.compile("^Submit|^Resubmit")).last; print("submit offered before the declaration:",await s.is_enabled())
    await cb.check(); await expect(s).to_be_enabled(); await s.click(); await p.wait_for_timeout(1500)
    d=p.get_by_role("alertdialog"); 
    if await d.count(): print((await d.inner_text())[:300]); await d.get_by_role("button").last.click()
    await p.wait_for_timeout(4000); print(await toasts(p)); await p.reload(); await settle(p); print((await m.inner_text()).replace("\n"," | ")[120:560]); await shot(p,"T09-03-B-submitted")
    q("submit twice","m-institution-c","returns_submit_filing",{"_version_id":V(),"_declaration_accepted":True})
run(main)
