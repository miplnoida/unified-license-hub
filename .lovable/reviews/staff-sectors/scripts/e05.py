from api import *
import urllib.request
AP=sql("select id from applications where application_number='APP-2026-000007'"); ST=sql(f"select id from sla_stage_instances where entity_id::text='{AP}' and state<>'completed'")
print("application",AP,"officer:",sql(f"select p.email from applications a join profiles p on p.id=a.assigned_to where a.id='{AP}'"))
print("deadline moved back 5 h for this check:",sql(f"update sla_stage_instances set due_at=now()-interval '5 hours' where id='{ST}' returning stage_name,due_at"))
def job():
    rq=urllib.request.Request("http://127.0.0.1:8001/functions/v1/sla-escalation-sweep",data=b"{}",headers={"apikey":os.environ["SUPABASE_SERVICE_ROLE_KEY"],"Authorization":"Bearer "+os.environ["SUPABASE_SERVICE_ROLE_KEY"],"Content-Type":"application/json"},method="POST")
    try: r=urllib.request.urlopen(rq); return r.status,r.read().decode()[:500]
    except urllib.error.HTTPError as e: return e.code,e.read().decode()[:300]
told=lambda t: sql(f"select p.email||' ['||coalesce(p.role::text,'')||'] '||n.title from notifications n join profiles p on p.id=n.user_id where n.created_at>'{t}' order by 1")
for w in("sup","A","h.marquis@qa.olras.invalid",None): s,r=rest(w,"POST","/functions/v1/sla-escalation-sweep",{}); print("job started by",w,"->",s,str(r)[:90])
for n in (1,2,3):
    t=sql("select now()"); print("RUN",n,job()); time.sleep(2); print("told:\n",told(t) or "nobody")
print("events:",sql(f"select event_type,metadata->>'kind',metadata->>'escalation_role',metadata->>'recipient_count' from sla_stage_events where stage_instance_id='{ST}' order by occurred_at"))
print("tiers sent:",sql(f"select tier,recipients from sla_escalation_dispatches where entity_id='{AP}'"))
print("holders of the Licensing Supervisor role:",sql("select p.email||' '||coalesce(g.name,'') from sec_user_roles u join sec_roles r on r.id=u.role_id join profiles p on p.id=u.user_id left join regulators g on g.id=p.regulator_id where r.name='Licensing Supervisor' and u.status='active'"))
