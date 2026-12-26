import sys; sys.path.insert(0,'/tmp/ss')
from n25 import *
W=sys.argv[1]
for g in (lib.R1,"8dd8ac87-4e11-4a6b-8991-bf88cb03d7c3"):
    t=sql("select clock_timestamp()"); print(srv("/functions/v1/dispatch-notification-event",{"event_key":"conduct_supervision_unresolved_risk_digest","entity_type":"conduct_supervision_loop","entity_id":g,"payload":{"total":1,"by_severity":{"high":1},"items":[],"dashboard_url":"/conduct/supervision-loop"},"reminder_window":W}))
    print(sql(f"select n.channel||' '||string_agg(p.email||' ['||coalesce(r.code,'-')||']',', ' order by p.email) from notifications n join profiles p on p.id=n.user_id left join regulators r on r.id=p.regulator_id where n.created_at>'{t}' group by n.channel"))
