from api import *
AP=sql("select id from applications where application_number='APP-2026-000006'"); ST=sql(f"select id from sla_stage_instances where entity_id::text='{AP}'")
print("deadline moved back 5 h for this check only:",sql(f"update sla_stage_instances set due_at=now()-interval '5 hours' where id='{ST}' returning due_at"))
import urllib.request,time
def fn(name,body={}):
    rq=urllib.request.Request("http://127.0.0.1:8001/functions/v1/"+name,data=json.dumps(body).encode(),headers={"apikey":os.environ["SUPABASE_SERVICE_ROLE_KEY"],"Authorization":"Bearer "+os.environ["SUPABASE_SERVICE_ROLE_KEY"],"Content-Type":"application/json"},method="POST")
    try: r=urllib.request.urlopen(rq); return r.status,r.read().decode()[:600]
    except urllib.error.HTTPError as e: return e.code,e.read().decode()[:300]
for w in("sup","A","h.marquis@qa.olras.invalid",None): s,r=rest(w,"POST","/functions/v1/sla-escalation-sweep",{}); print("started by",w,s,str(r)[:100],flush=True)
t=time.time(); print("sweep:",fn("sla-escalation-sweep"),round(time.time()-t),flush=True)
print("events:",sql(f"select event_type,metadata->>'kind',metadata->>'escalation_role',metadata->>'recipient_count' from sla_stage_events where stage_instance_id='{ST}' order by occurred_at"))
time.sleep(3)
print("queue:",sql(f"select id,event_key,status,qa_origin from notification_event_queue where created_at>now()-interval '3 minutes' and event_key ~* 'sla|escal'"))
print("notices:",sql("select p.email,n.title,n.created_at::time(0) from notifications n join profiles p on p.id=n.user_id where n.created_at>now()-interval '3 minutes' order by 3,1"))
