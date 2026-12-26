from cfg4 import *
from peek import settle
import api,random
P="1758"+str(random.randint(1000000,9999999))
async def main(b):
    # a real change by an officer on screen
    _,s=await login(b,"A",True); n=s.locator("main"); await s.goto(BASE+"/profile"); await settle(s)
    before=sql(f"select phone from profiles where email='{E['A']}'"); ph=n.get_by_label(re.compile("Phone|Telephone",re.I)).first
    if not await ph.count(): await ctl(s)
    if not await ph.is_editable():
        await n.get_by_role("button",name=re.compile("Edit",re.I)).first.click()
    await ph.fill(P); await n.get_by_role("button",name=re.compile("Save",re.I)).first.click(); await s.wait_for_timeout(2500); print("change saved:",await toasts(s),"was",before,"now",sql(f"select phone from profiles where email='{E['A']}'")); await s.reload(); await settle(s); print("kept after reload:",await n.get_by_label(re.compile("Phone|Telephone",re.I)).first.input_value())
    # a refused page
    await s.goto(BASE+"/admin/security-audit"); await settle(s); print("refused page:",(await n.first.inner_text())[:120].replace("\n","|"))
    for w in ("struct","aud","admin"):
        _,s=await login(b,w,True); n=s.locator("main")
        for r in ("/admin/audit-logs","/admin/security-events","/admin/audit-export"):
            await s.goto(BASE+r); await settle(s); x=(await n.first.inner_text()).replace("\n","|"); print("==",w,r,x[:700]); await shot(s,"T19-04-"+w+r.replace("/","-"))
run(main)
