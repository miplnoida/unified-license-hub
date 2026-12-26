from api import *
def tr(w,n,l):
    a=sql(f"select id from applications where application_number='APP-2026-00000{n}'"); i,s=sql(f"select id||' '||current_step_id from workflow_instances where entity_id='{a}'").split(); q=f"select md5(a::text) from applications a where id='{a}'"; b=sql(q); r=rest(w,"POST","/functions/v1/perform-workflow-action",{"application_id":a,"instance_id":i,"step_id":s,"action_type":"approve","comments":"Authority check"}); print(f"{l:44} APP-{n} -> {r[0]} {r[1].get('code') or r[1].get('error')} unchanged={b==sql(q)}")
tr("A",3,"officer deciding the final step"); tr("C",5,"officer deciding own recommendation"); tr("C",3,"officer outside the sector"); tr("ro",5,"read-only"); tr("fin",5,"finance"); tr("other",5,"another regulator"); tr("B",5,"responsibility ended"); tr(None,5,"signed out")
from reg import mail
tr(mail("r4"),5,"the applicant"); tr(mail("r3"),5,"another applicant")
