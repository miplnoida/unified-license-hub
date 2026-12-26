from cfg4 import *
from peek import settle
async def main(b):
    _,p=await login(b,"fp-sup"); m=p.locator("main"); await p.goto(BASE+"/fpa/determinations"); await settle(p); await ctl(p)
    await m.get_by_role("button",name=re.compile("New|Record|Issue",re.I)).first.click(); await p.wait_for_timeout(1500); await snap(p,3500)
run(main)
