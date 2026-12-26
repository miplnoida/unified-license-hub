from cfg4 import *
from peek import settle
import api; from n25 import srv,told,others,kick
SUBJ="Missing auditor certificate for the third quarter"
Q=f"select id from correspondence_threads where subject='{SUBJ}'"
async def main(b):
    _,p=await login(b,"corr",True); m=p.locator("main")
    if not sql(Q):
        await p.goto(BASE+"/correspondence/inbox"); await settle(p); await m.get_by_role("button",name="Capture correspondence").click(); d=p.get_by_role("dialog"); await expect(d).to_be_visible(); go=d.get_by_role("button",name="Capture & auto-route")
        await d.get_by_placeholder("Full name").fill("Marlon Hippolyte"); await d.get_by_placeholder("name@example.com").fill("m1415-institution-a@qa.olras.invalid"); await d.get_by_placeholder("Search entity…").fill("Soufriere"); await d.get_by_role("combobox",name=re.compile("Link to licensee")).click(); await p.get_by_role("option",name=re.compile("Soufriere")).first.click()
        await d.get_by_placeholder("Brief subject line").fill(SUBJ); await d.get_by_placeholder(re.compile("Transcribe")).fill("We ask when the certificate is due."); await go.click(); await expect(p.get_by_text(re.compile("COR-2026-")).first).to_be_visible(); await p.wait_for_timeout(2500)
    T=sql(Q); print("letter",sql(f"select reference from correspondence_threads where id='{T}'")); await p.goto(BASE+f"/correspondence/{T}"); await settle(p)
    if not sql(f"select coalesce(assigned_officer_id::text,'') from correspondence_threads where id='{T}'"):
        await m.get_by_role("tab",name="Assign",exact=True).click(); tp=m.get_by_role("tabpanel"); await tp.get_by_role("combobox").last.click(); await p.get_by_role("option",name=re.compile("Priscilla")).click(); await tp.get_by_role("button",name=re.compile("Assign|Save",re.I)).last.click(); await p.wait_for_timeout(2000)
    if sql(f"select thread_state from correspondence_threads where id='{T}'")!="pending_response":
        await m.get_by_role("textbox",name="Write your message…").or_(m.locator("[contenteditable=true]")).first.fill("Please send the signed auditor certificate."); await m.get_by_role("button",name="Send",exact=True).click(); await p.wait_for_timeout(3000)
    st=lambda: sql(f"select thread_state,response_due_at,sla_warned_at is not null,sla_breached_at is not null from correspondence_threads where id='{T}'"); print("state",st())
    for lab,iv in (("warning","+interval '3 hours'"),("breach","-interval '1 hour'")):
        sql(f"update correspondence_threads set response_due_at=now(){iv} where id='{T}'"); t=sql("select now()"); print(lab,"- deadline moved by hand; job:",sql("select correspondence_sla_sweep()"),"sender:",kick()[1][:120],st()); print(told(t) or "nobody told"); print("other regulators' staff told:",others(t))
        t=sql("select now()"); print("again:",sql("select correspondence_sla_sweep()")[-28:]); kick(); print(told(t) or "nobody told again")
    for w in("corr","sup"):
        _,s=await login(b,w,True); n=s.locator("main"); await s.goto(BASE+f"/correspondence/{T}"); await settle(s); print(w,(await n.inner_text()).replace("\n"," | ")[90:560]); await shot(s,"T16-05-C-final-"+w)
        await s.goto(BASE+"/notifications"); await settle(s); x=(await n.inner_text()).replace("\n"," | "); i=x.find(SUBJ[:20]); print(w,"notice:",x[max(0,i-200):i+120] if i>0 else "NOT SHOWN "+x[:300]); await shot(s,"T16-05-C-notices-"+w)
        if w=="sup" and i>0:
            await n.get_by_text(re.compile(SUBJ[:20])).first.click(); await p.wait_for_timeout(2500); print("notice opens",s.url)
    for w in("corr-other","m04-supervisor-other@qa.olras.invalid"):
        _,s=await login(b,w,True); await s.goto(BASE+f"/correspondence/{T}"); await settle(s); print(w,"opens it:",(await s.locator("main").first.inner_text()).replace("\n"," | ")[:200]); await shot(s,"T16-05-C-other-"+w[:12]); await s.context.close()
    print(sql(f"select action,detail from correspondence_events where thread_id='{T}' order by created_at"))
run(main)
