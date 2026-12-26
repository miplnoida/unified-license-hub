from cfg4 import *
from peek import settle
import api,urllib.request,time
T=sql("select id from correspondence_threads where subject like 'Late submission%'"); st=lambda: sql(f"select t.thread_state,p.email,t.response_due_at,t.sla_warned_at is not null,t.sla_breached_at is not null from correspondence_threads t left join profiles p on p.id=t.assigned_officer_id where t.id='{T}'")
def srv(path,body={}):
    rq=urllib.request.Request("http://127.0.0.1:8001"+path,data=json.dumps(body).encode(),headers={"apikey":os.environ["SUPABASE_SERVICE_ROLE_KEY"],"Authorization":"Bearer "+os.environ["SUPABASE_SERVICE_ROLE_KEY"],"Content-Type":"application/json"},method="POST")
    try: return json.loads(urllib.request.urlopen(rq).read() or b"null")
    except urllib.error.HTTPError as e: return e.code,e.read().decode()[:300]
async def main(b):
    _,p=await login(b,"corr"); m=p.locator("main"); await p.goto(BASE+f"/correspondence/{T}"); await settle(p)
    if "|"==st()[4:5] or not sql(f"select coalesce(assigned_officer_id::text,'') from correspondence_threads where id='{T}'"):
        await m.get_by_role("tab",name="Assign",exact=True).click(); await p.wait_for_timeout(1500); await ctl(p); tp=m.get_by_role("tabpanel"); cbs=tp.get_by_role("combobox"); print(await cbs.count())
        await cbs.last.click(); print("officers offered:",await p.get_by_role("option").all_inner_texts()); await p.get_by_role("option",name=re.compile("Priscilla")).click(); await tp.get_by_role("button",name=re.compile("Assign|Save",re.I)).last.click(); await p.wait_for_timeout(2000); print("assign:",await toasts(p),st())
    if sql(f"select thread_state from correspondence_threads where id='{T}'")!="pending_response":
        await m.get_by_role("textbox",name="Write your message…").or_(m.locator("[contenteditable=true]")).first.fill("Please send the completed liquidity schedule."); await m.get_by_role("button",name="Send",exact=True).click(); await p.wait_for_timeout(3000); print("send:",await toasts(p),st())
    for w in("m-institution-a","m-institution-b","A","corr-other","m-readonly",None): print("change the deadline",w,api.rpc(w,"correspondence_set_pending_response",{"_thread_id":T,"_due_at":"2027-06-01T00:00:00Z","_note":"Attempt"})[0:2])
    print("state",st())
    if "f|f" in st().replace("false","f"):
        sql(f"update correspondence_threads set response_due_at=now()+interval '3 hours' where id='{T}'"); print("deadline moved to 3 h ahead for this check; job:",srv("/rest/v1/rpc/correspondence_sla_sweep"),st())
        sql(f"update correspondence_threads set response_due_at=now()-interval '1 hour' where id='{T}'"); print("deadline moved to 1 h ago; job:",srv("/rest/v1/rpc/correspondence_sla_sweep"),st()); print("again:",srv("/rest/v1/rpc/correspondence_sla_sweep"))
        for i in range(2): print("notice worker:",str(srv("/functions/v1/notification-event-queue-worker"))[:140])
    print("told:",sql(f"select p.email,n.title from notifications n join profiles p on p.id=n.user_id where n.title ~* 'response|correspond|deadline' order by n.created_at"))
    for w in("m-institution-a","sup","corr"): print("job by",w,api.rpc(w,"correspondence_sla_sweep",{})[0])
    for w in ("corr","sup"):
        _,s=await login(b,w,True); n=s.locator("main"); await s.goto(BASE+"/correspondence/inbox"); await settle(s); t=(await n.inner_text()).replace("\n"," | "); i=t.find("Open |"); print("queue",w,t[i:i+260]," ROW ",t[t.find("COR-2026"):][:330]); await shot(s,"T16-05-C-queue-"+w); await s.goto(BASE+f"/correspondence/{T}"); await settle(s); print(w,(await n.inner_text()).replace("\n"," | ")[90:650]); await shot(s,"T16-05-C-thread-"+w)
    print(sql(f"select action,detail,visible_to_licensee from correspondence_events where thread_id='{T}' order by created_at"))
run(main)
