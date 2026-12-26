from cfg4 import *
from peek import settle
async def main(b):
    _,o=await login(b,"C"); n=o.locator("main"); await o.goto(BASE+"/profile"); await settle(o)
    f=n.get_by_text("Department",exact=True).locator("xpath=following::input[1]"); await f.fill("Banking licensing"); await n.get_by_role("button",name=re.compile("^Save")).first.click(); await o.wait_for_timeout(2000); print("officer saves department:",await toasts(o)); await o.reload(); await settle(o); print("after reload:",await n.get_by_text("Department",exact=True).locator("xpath=following::input[1]").input_value()); await shot(o,"T02-05-A-department")
    _,s=await login(b,"struct",True); m=s.locator("main"); await s.goto(BASE+"/admin/people-access"); await settle(s); print((await m.inner_text()).replace("\n"," | ")[:700]); q=m.get_by_role("textbox").first; await q.fill("Caleb"); await s.wait_for_timeout(1500); await ctl(s); await m.get_by_text("Caleb Augustin").first.click(); await settle(s); print((await m.inner_text()).replace("\n"," | ")[:3000]); await shot(s,"T02-05-C-people-access")
    await s.goto(BASE+"/workflows"); await settle(s); print("workflows as security administrator:",(await m.inner_text()).replace("\n"," | ")[:200])
run(main)
