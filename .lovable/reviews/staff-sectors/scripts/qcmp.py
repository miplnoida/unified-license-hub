"""Queue results for every account, filter, order and page."""
from api import *
from lib import E
import hashlib
R="8dd8ac87-4e11-4a6b-8991-bf88cb03d7c3"; aid=sql("select id from auth.users where email='officer-101@qa.olras.invalid'"); sec=sql("select sector_id from licensees where name='Piton Commercial Bank Ltd'")
F={"default":{}, "stage":{"_stages":["REGULATORY_REVIEW","SUBMITTED_INTAKE"]},"status":{"_statuses":["submitted"]},"sla":{"_sla_states":["breached"]},"waiting":{"_waiting_on":"applicant"},"category":{"_categories":["PRE_LICENCE"]},"regulator":{"_regulator_id":R},"sector":{"_sector_id":sec},"mine":{"_assigned_to":aid},"unassigned":{"_unassigned":True},"priority":{"_priorities":["critical","high"]},"search":{"_search":"Ltd"},"number":{"_search":"PERF-001"},"closed":{"_include_closed":True,"_include_drafts":True}}
for x in "sla submitted_asc submitted_desc applicant app_number".split(): F["sort-"+x]={"_sort":x}
F["page2"]={"_offset":25}; F["page40"]={"_offset":975}; F["big"]={"_limit":200}
out={}
for w in E:
    for k,a in F.items():
        if w not in("A","B","sup","admin","other","ro","app") and k not in("default","closed"): continue
        s,b=rpc(w,"application_work_queue",a)
        if isinstance(b,list):
            for r in b: r.pop("applicant_id",None)
            out[w+"/"+k]=[s,b[0]["total_count"] if b else 0,hashlib.md5(json.dumps(b,sort_keys=True).encode()).hexdigest(),[r["application_number"] for r in b]]
        else: out[w+"/"+k]=[s,str(b)[:100]]
json.dump(out,open(sys.argv[1],"w")); print(len(out),{k:v[:2] for k,v in out.items() if k.endswith("default")})
