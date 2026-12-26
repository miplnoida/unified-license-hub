import sys; sys.path.insert(0,'/tmp/ss')
from api import *
SK=os.environ["SUPABASE_SERVICE_ROLE_KEY"]
def srv(path,body):
    rq=urllib.request.Request("http://127.0.0.1:8001"+path,data=json.dumps(body).encode(),headers={"apikey":SK,"Authorization":"Bearer "+SK,"Content-Type":"application/json"},method="POST")
    try: r=urllib.request.urlopen(rq); return r.status,r.read().decode()[:260]
    except urllib.error.HTTPError as e: return e.code,e.read().decode()[:260]
def told(t,x=""): return sql(f"select n.title||' -> '||string_agg(p.email||' ['||coalesce(g.code,'-')||']',', ' order by p.email)||' link '||string_agg(distinct coalesce(n.source_route,'-'),',') from notifications n join profiles p on p.id=n.user_id left join regulators g on g.id=p.regulator_id where n.created_at>'{t}' {x} group by n.title order by 1")
def others(t): return sql(f"select count(*) from notifications n join profiles p on p.id=n.user_id left join regulators g on g.id=p.regulator_id where n.created_at>'{t}' and is_internal_staff(p.id) and not is_super_admin(p.id) and g.code is distinct from 'QAB1'")
def kick():
    for _ in range(4): r=srv("/functions/v1/notification-event-queue-worker",{}); time.sleep(1)
    return r
if __name__=="__main__":
    TH=sql("select id from correspondence_threads where reference='COR-2026-000001'")
    print("== overdue letter"); sql(f"update correspondence_threads set thread_state='pending_response',response_due_at=now()-interval '1 hour', sla_warned_at=null, sla_breached_at=null where id='{TH}'")
    for n in (1,2,3):
        t=sql("select now()"); print("run",n,"job:",sql("select correspondence_sla_sweep()") ,"sender:",kick()); print(told(t) or "nobody told"); print("other regulators' staff told:",others(t))
    A="8fabcfe8-bbc0-4d9c-aef6-127f453da79c"
    print("== Fit & Proper notices")
    for ev in ("fp.committee_ready","fp.screening_completed","fp.committee_decision","fp_committee_decision_recorded"):
        pl=sql(f"select payload from notification_event_queue where event_key='{ev}' and entity_id='{A}' order by created_at desc limit 1") or sql(f"select payload from notification_event_queue where entity_id='{A}' order by created_at desc limit 1")
        for n in (1,2):
            t=sql("select now()"); print(ev,"sent" if n==1 else "repeated",srv("/functions/v1/dispatch-notification-event",{"event_key":ev,"entity_type":"fp_assessment","entity_id":A,"payload":json.loads(pl),"reminder_window":"check-25"})); print(told(t) or "nobody told"); print("other regulators' staff told:",others(t))
    print("== unknown and missing records")
    for ty,i in (("fp_assessment","00000000-0000-4000-8000-00000000dead"),("mystery_record",A),("fp_assessment",None),(None,None)):
        t=sql("select now()"); print(ty,i,srv("/functions/v1/dispatch-notification-event",{"event_key":"fp.committee_ready","entity_type":ty,"entity_id":i,"payload":{}})); print("staff told:",sql(f"select count(*) from notifications n where n.created_at>'{t}' and is_internal_staff(n.user_id) and not is_super_admin(n.user_id)"))
    print("== files on the assessment"); 
    for w in ("fp","fp-sup","comm","m04-supervisor-other@qa.olras.invalid","fp-other","fp-sup-other","m-readonly"):
        u=sql(f"select id from profiles where email='{lib.E.get(w,w)}'"); print(f"{w:42}",sql(f"select document_open_to('{u}','fp_assessment','{A}'), document_open_to('{u}','mystery_record','{A}'), document_open_to('{u}','fp_assessment','00000000-0000-4000-8000-00000000dead')"))
