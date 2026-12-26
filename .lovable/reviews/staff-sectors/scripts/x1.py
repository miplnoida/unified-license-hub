from cfg4 import *
from peek import settle
async def main(b):
    _,p=await login(b,"fp"); m=p.locator("main"); await p.goto(BASE+"/fpa/initiation"); await settle(p); print((await m.inner_text()).replace("\n"," | ")[:900]); await ctl(p)
    await p.goto(BASE+"/fpa/individuals"); await settle(p); print((await m.inner_text()).replace("\n"," | ")[:600]); await ctl(p)
    nb=m.get_by_role("button",name=re.compile("Add|New|Create|Register",re.I)).first
    if await nb.count(): await nb.click(); await p.wait_for_timeout(1500); await snap(p,3500)
run(main)
