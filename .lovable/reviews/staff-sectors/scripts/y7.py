from cfg4 import *
from peek import settle
async def main(b):
    _,p=await login(b,"admin"); m=p.locator("main"); await p.goto(BASE+"/fpa/committee"); await settle(p); await ctl(p)
    await m.get_by_role("button",name=re.compile("New Committee")).first.click(); d=p.get_by_role("dialog"); await expect(d).to_be_visible(); await snap(p,2500)
run(main)
