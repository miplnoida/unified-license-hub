from cfg4 import *
from peek import settle
AS=sql("select id from fp_assessments limit 1")
async def main(b):
    _,p=await login(b,sys.argv[1]); await p.goto(BASE+f"/fpa/assessments/{AS}"); await settle(p); m=p.locator("main"); print((await m.inner_text()).replace("\n"," | ")[:3500]); await ctl(p); await shot(p,"T05-04-workspace")
run(main)
