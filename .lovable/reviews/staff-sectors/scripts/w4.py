from cfg4 import *
from peek import settle
async def main(b):
    _,p=await login(b,"admin"); m=p.locator("main"); await p.goto(BASE+"/settings/licensing-prerequisites"); await settle(p); await m.get_by_role('combobox',name='Working regulator').click(); await p.get_by_role('option',name='QA-B1 Regulator').click(); await settle(p); print((await m.inner_text()).replace("\n"," | ")[:1500]); await ctl(p); await m.get_by_role('button',name='Add setting').click(); await p.wait_for_timeout(1000); await snap(p,2500)
run(main)
