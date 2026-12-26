import sys; sys.path.insert(0,'/tmp/ss')
from n25 import *
import re
print("old due dates",sql("select string_agg(id||'='||due_date,' ') from conduct_investigations"))
sql("update conduct_investigations set due_date=current_date-3")
fe=lib.rest
for w in ("m-conduct-sup","m-conduct-other","m-institution-a",None): print("job started by",w,fe(w,"POST","/functions/v1/conduct-supervision-loop-digest",{})[0])
for n in (1,2):
    t=sql("select now()"); print("run",n,srv("/functions/v1/conduct-supervision-loop-digest",{})); 
    for _ in range(3): kick()
    print(sql(f"select p.email||' ['||coalesce(g.code,'-')||'] '||n.title||' | '||n.message||' | '||coalesce(n.source_route,'-') from notifications n join profiles p on p.id=n.user_id left join regulators g on g.id=p.regulator_id where n.created_at>'{t}' order by 1") or "nobody told")
    print("queue",sql(f"select event_key,status,entity_id,payload->'items' from notification_event_queue where created_at>'{t}'"))
for w in ("m-conduct","m-conduct-sup","m-conduct-other","admin","m-institution-a"):
    print("==",w)
    for f,a in (("conduct_supervision_unresolved_risks",{}),("conduct_overview",{}),("conduct_supervision_loop_summary",{"_from":"2025-01-01","_to":"2027-12-31"}),("conduct_supervision_loop_cases",{"_from":"2025-01-01","_to":"2027-12-31","_stage":"investigated"})):
        s,b=rpc(w,f,a); t=json.dumps(b); print("  ",f,s,sorted(set(re.findall("Soufriere|Vieux Fort|Piton|Gros Islet",t))),t[:160] if s!=200 else "")
    for l in sql("select i.id||'|'||l.name from conduct_investigations i join licensees l on l.id=i.licensee_id").splitlines():
        i,nm=l.split("|"); print("   case",nm,rpc(w,"conduct_investigation_case",{"_investigation_id":i})[0])
