from cfg4 import *
from peek import settle
async def main(b):
    _,p=await login(b,"A"); m=p.locator("main"); L=sql("select id from licenses where license_number='LIC-2026-000001'"); await p.goto(BASE+f"/licenses/{L}"); await settle(p); print(p.url,(await m.inner_text()).replace("\n"," | ")[:1800]); await ctl(p)
run(main)
