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
    c,p=await login(b,"pol-maker"); await p.goto(BASE+L); await ready(p); await p.get_by_role("button",name=re.compile("New|Create|Add")).first.click()
    await p.get_by_role("combobox",name="Policy area").click(); print("areas:",await p.get_by_role("option").all_inner_texts()); await p.get_by_role("option",name=re.compile("deadline|SLA|service level|time",re.I)).first.click()
    await pick(p,"Supervisory domain",re.compile("Prudential")); await pick(p,"Regulator","QAB1")
    await p.get_by_role("textbox",name="Code").fill("PRU-FU-DEADLINE"); await p.get_by_role("textbox",name="Name").fill("Prudential follow-up deadlines"); await shot(p,"T01-04-create")
    await p.get_by_role("button",name="Create draft").click(); await p.wait_for_url(re.compile(L+"/[0-9a-f-]{36}")); cid=p.url.rsplit("/",1)[1]; open("/tmp/ss/pol_id","w").write(cid); await expect(p.get_by_role("button",name="Save dates")).to_be_visible(); print("draft:",await btns(p))
    # B: empty draft cannot be submitted; dates out of order are refused
    if "Submit for approval" in await btns(p):
        await p.get_by_role("button",name="Submit for approval",exact=True).click(); await p.locator("#pc-rationale").fill("Submitting with nothing in it."); await p.get_by_role("dialog").get_by_role("button",name="Confirm").click(); await expect(p.get_by_text(re.compile("refus|cannot|could not|at least|required",re.I)).first).to_be_visible(); print("B empty:",(await toasts(p))[-1:],(await p.get_by_role("dialog").inner_text())[-250:] if await p.get_by_role("dialog").count() else ""); 
        if await p.get_by_role("dialog").count(): await p.get_by_role("dialog").get_by_role("button",name="Cancel").click()
    await p.locator("#pc-eff-from").fill("2027-01-01"); await p.locator("#pc-eff-to").fill("2026-12-01"); await p.get_by_role("button",name="Save dates").click(); await expect(p.get_by_text("Save refused").first).to_be_visible(); print("B dates:",await toasts(p)); await shot(p,"T01-04-B-dates")
    await p.locator("#pc-eff-from").fill("2026-12-24"); await p.locator("#pc-eff-to").fill("2027-12-31"); await p.get_by_role("button",name="Save dates").click(); await expect(p.get_by_text("Period of effect saved").first).to_be_visible()
    await p.get_by_role("button",name=re.compile("^Add")).click(); await p.locator("#pc-0-rule_code").fill("PRU-FOLLOWUP-01"); await p.locator("#pc-0-stage").fill("Follow-up review"); await p.locator("#pc-0-duration_days").fill("20")
    await p.locator("#pc-0-calendar_mode").click(); await p.get_by_role("option",name="Business Days",exact=True).click(); await p.locator("#pc-0-breach_severity").click(); await p.get_by_role("option",name="Medium",exact=True).click(); await p.locator("#pc-0-warning_percentage").fill("75")
    await p.get_by_role("button",name="Save draft").click(); await expect(p.get_by_text("Draft saved").first).to_be_visible()
    await tr(p,"Submit for approval","Submitted for independent approval at QA-B1."); await expect(p.get_by_role("button",name="Submit for approval",exact=True)).to_have_count(0); print("maker after submit:",await btns(p)); await shot(p,"T01-04-A-submitted")
    for w in("pol-maker","pol-ro","pol-approver-other",None):
        if w and w!="pol-maker": await login(b,w)
        print("B approve by",w,rpc(w,"supervisory_policy_component_lifecycle",{"_component_id":cid,"_to_status":"APPROVED","_rationale":"Attempt by the wrong person."})[:2])
    c,q=await login(b,"pol-approver"); await q.goto(BASE+L); await expect(q.get_by_text("Waiting for approval").first).to_be_visible(); await q.goto(BASE+L+"/"+cid); await expect(q.get_by_role("button",name="Approve",exact=True)).to_be_visible()
    await tr(q,"Approve","Reviewed against the QA-B1 prudential follow-up standard."); await expect(q.get_by_role("button",name="Activate",exact=True)).to_be_visible(); await tr(q,"Activate","Brought into force for QA-B1 prudential work."); await expect(q.get_by_role("button",name="Retire",exact=True)).to_be_visible(); await shot(q,"T01-04-A-active")
    print("B change an active version:",rpc("pol-maker","supervisory_policy_component_save",{"_component_id":cid,"_payload":{"items":[]}})[:2])
    await p.reload(); await expect(p.get_by_role("button",name="New version",exact=True)).to_be_visible(); await p.get_by_role("button",name="New version",exact=True).click(); await p.locator("#pc-newversion").fill("1.1"); await p.locator("#pc-version-rationale").fill("Follow-up reviews shortened from 20 to 15 business days."); await p.get_by_role("dialog").get_by_role("button",name=re.compile("Create")).click()
    await p.wait_for_function("(c)=>location.pathname.length>50&&!location.pathname.endsWith(c)",arg=cid); new=p.url.rsplit("/",1)[1]; await expect(p.get_by_role("button",name="Save draft")).to_be_visible(); await p.locator("#pc-0-duration_days").fill("15"); await p.get_by_role("button",name="Save draft").click(); await expect(p.get_by_text("Draft saved").first).to_be_visible()
    await p.locator("#pc-eff-from").fill("2027-01-01"); await p.locator("#pc-eff-to").fill(""); await p.get_by_role("button",name="Save dates").click(); await expect(p.get_by_text("Period of effect saved").first).to_be_visible(); await tr(p,"Submit for approval","Version 1.1 submitted for independent approval.")
    await q.goto(BASE+L+"/"+new); await tr(q,"Approve","Shorter follow-up period reviewed and agreed."); await expect(q.get_by_role("button",name="Activate",exact=True)).to_be_visible(); await tr(q,"Activate","Version 1.1 brought into force; replaces 1.0."); await expect(q.get_by_role("button",name="Retire",exact=True)).to_be_visible()
    c2,q2=await login(b,"pol-approver",True); await q2.goto(BASE+L); await ready(q2); await expect(q2.get_by_role("row").nth(1)).to_be_visible(); print("C register after new sign-in:",[r.replace("\n"," ")[:160] for r in await q2.get_by_role("row").all_inner_texts()][:4]); await shot(q2,"T01-04-C-register")
    await q2.goto(BASE+L+"/"+cid); await expect(q2.get_by_text("Superseded").first).to_be_visible(); t=await q2.locator("main").inner_text(); print("v1.0:",t[t.find("History"):][:500].replace("\n"," | "))
    await q2.goto(BASE+L+"/"+new); await tr(q2,"Retire","Withdrawn: follow-up deadlines move to the main standard."); await expect(q2.get_by_text("Retired").first).to_be_visible(); await q2.reload(); await expect(q2.get_by_text("Retired").first).to_be_visible(); await shot(q2,"T01-04-A-retired"); print("retired:",await btns(q2))
run(main)
