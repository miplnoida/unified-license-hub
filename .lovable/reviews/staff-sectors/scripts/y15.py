from cfg4 import *
from peek import settle
import o1
async def tabs(p,ent,names,pre):
    m=p.locator("main"); await p.goto(BASE+f"/entities/{ent}"); await settle(p); print("TABS",await m.get_by_role("tab").all_inner_texts()); print((await m.inner_text()).replace("\n"," | ")[:900]); print("links:",sorted(set(await m.locator("a").evaluate_all("a=>a.map(x=>x.getAttribute('href'))")))[:40]); await shot(p,pre)
async def main(b):
    ent=sys.argv[2]; _,p=await login(b,sys.argv[1],True); await tabs(p,ent,[],"T03-06-overview-"+sys.argv[1])
run(main)
