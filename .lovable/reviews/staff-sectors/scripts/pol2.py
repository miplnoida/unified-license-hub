from lib import *
from api import rpc
for k in("maker","approver","approver-other"): E["pol-"+k]=f"qa-m01-policy-{k}@qa.olras.invalid"
E["pol-ro"]="qa-m01-read-only@qa.olras.invalid"
L="/admin/supervisory-policy-components"
async def pick(p,label,opt):
    await p.get_by_role("combobox",name=label,exact=True).click(); print(label,(await p.get_by_role('option').all_inner_texts())[:12]); await p.get_by_role("option",name=opt).first.click()
async def tr(p,btn,why):
    await p.get_by_role("button",name=btn,exact=True).click(); await p.locator("#pc-rationale").fill(why); await p.get_by_role("dialog").get_by_role("button",name="Confirm").click(); await expect(p.get_by_role("dialog")).to_have_count(0)
async def btns(p): return [t for t in await p.locator("main").get_by_role("button").all_inner_texts() if t in("Submit for approval","Return to draft","Approve","Activate","Retire","New version","Save draft","Save dates")]
async def main(b):
    from api import sql
    cid=open("/tmp/ss/pol_id").read(); 
    c,p=await login(b,"pol-maker"); await p.goto(BASE+L); await ready(p); print("register:",[r.replace("\n"," ")[:140] for r in await p.get_by_role("row").all_inner_texts()])
    r=p.get_by_role("row").filter(has_text="1.1").filter(has_text="Draft").first; await r.click(); await p.wait_for_url(re.compile(L+"/[0-9a-f-]{36}")); new=p.url.rsplit("/",1)[1]; await expect(p.get_by_role("button",name="Save dates")).to_be_visible(); await expect(p.get_by_text("Unsaved changes")).to_have_count(0); print(await p.locator("#pc-eff-from").input_value(),await p.locator("#pc-eff-to").input_value(),await btns(p),await p.locator("#pc-0-duration_days").input_value())
    await p.locator("#pc-eff-from").fill("2027-01-01"); await expect(p.get_by_role("button",name="Save dates")).to_be_enabled(); await p.get_by_role("button",name="Save dates").click(); await expect(p.get_by_text("Period of effect saved").first).to_be_visible(); await tr(p,"Submit for approval","Version 1.1 submitted for independent approval."); await expect(p.get_by_role("button",name="Return to draft",exact=True)).to_be_visible()
    c,q=await login(b,"pol-approver"); await q.goto(BASE+L+"/"+new); await tr(q,"Approve","Shorter follow-up period reviewed and agreed."); await expect(q.get_by_role("button",name="Activate",exact=True)).to_be_visible(); await tr(q,"Activate","Version 1.1 brought into force; replaces 1.0."); await expect(q.get_by_role("button",name="Retire",exact=True)).to_be_visible()
    c2,q2=await login(b,"pol-approver",True); await q2.goto(BASE+L); await ready(q2); await expect(q2.get_by_role("row").nth(1)).to_be_visible(); print("C register after new sign-in:",[r.replace("\n"," ")[:160] for r in await q2.get_by_role("row").all_inner_texts()][:4]); await shot(q2,"T01-04-C-register")
    await q2.goto(BASE+L+"/"+cid); await expect(q2.get_by_text("Superseded").first).to_be_visible(); t=await q2.locator("main").inner_text(); print("v1.0:",t[t.find("History"):][:500].replace("\n"," | "))
    await q2.goto(BASE+L+"/"+new); await tr(q2,"Retire","Withdrawn: follow-up deadlines move to the main standard."); await expect(q2.get_by_text("Retired").first).to_be_visible(); await q2.reload(); await expect(q2.get_by_text("Retired").first).to_be_visible(); await shot(q2,"T01-04-A-retired"); print("retired:",await btns(q2))
run(main)
