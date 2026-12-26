from q1 import *
from peek import settle
async def main(b):
    c,p=await login(b,"sup",True); m=p.locator("main"); await p.goto(BASE+"/notifications"); await settle(p); print((await m.inner_text()).replace("\n"," | ")[:900]); await shot(p,"E-04-supervisor-notice")
    x=m.get_by_text(re.compile("Escalated: Licensing Officer Review")).first; await x.click(); await p.wait_for_timeout(3000); print("opens:",p.url.replace(BASE,""))
    c,p=await login(b,"m04-supervisor-other@qa.olras.invalid"); m=p.locator("main"); await p.goto(BASE+"/notifications"); await settle(p); t=await m.inner_text(); print("other regulator's supervisor sees APP-6:","APP-2026-000006" in t); await shot(p,"E-04-other-regulator")
run(main)
