from cfg4 import *
from peek import settle
T=sql("select id from correspondence_threads where subject='Missing auditor certificate for the third quarter'")
async def main(b):
    _,s=await login(b,"admin",True); n=s.locator("main"); await s.goto(BASE+"/correspondence/inbox"); await settle(s); t=(await n.inner_text()).replace("\n"," | "); i=t.find("COR-2026-000003"); print("queue:",t[t.find("Open |"):][:220],"ROW",t[i:i+330]); await shot(s,"T16-05-C-final-queue-admin")
    await s.goto(BASE+f"/correspondence/{T}"); await settle(s); print("admin letter:",(await n.inner_text()).replace("\n"," | ")[90:560]); await shot(s,"T16-05-C-final-admin")
    _,s=await login(b,"m-institution-a",True); n=s.locator("main"); await s.goto(BASE+f"/entity/correspondence/{T}"); await settle(s); x=(await n.inner_text()).replace("\n"," | "); print("institution:",x[:500],"| internal deadline entries shown:", "breached" in x.lower()); await shot(s,"T16-05-C-final-institution")
run(main)
