from cfg4 import *
from peek import settle
async def main(b):
    _,p=await login(b,"comm"); m=p.locator("main"); await p.goto(BASE+"/fpa/committee"); await settle(p); await m.get_by_text("Bank Directors Fit & Proper Panel").first.click(); await p.wait_for_timeout(2000); await ctl(p); print((await m.inner_text()).replace("\n"," | ")[:2500])
run(main)
