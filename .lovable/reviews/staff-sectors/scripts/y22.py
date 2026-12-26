from cfg4 import *
from peek import settle
async def main(b):
    _,p=await login(b,"corr"); m=p.locator("main"); await p.goto(BASE+"/correspondence/inbox"); await settle(p); await m.get_by_role("button",name="Capture correspondence").click(); await p.wait_for_timeout(1500); await snap(p,3500)
run(main)
