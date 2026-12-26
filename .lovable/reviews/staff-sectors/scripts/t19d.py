from cfg4 import *
from peek import settle
import api
def fx(w,body):
    rq=api.urllib.request.Request("http://127.0.0.1:8001/functions/v1/audit-export",data=json.dumps(body).encode(),headers={"apikey":os.environ["SUPABASE_ANON_KEY"],"Authorization":"Bearer "+(api.tok(w) if w else os.environ["SUPABASE_ANON_KEY"]),"Content-Type":"application/json"},method="POST")
    try: r=api.urllib.request.urlopen(rq); return r.status,r.read().decode()[:130]
    except api.urllib.error.HTTPError as e: return e.code,e.read().decode()[:130]
fp=sql("select file_path from audit_export_jobs where file_path is not null order by created_at desc limit 1"); c=sql("select count(*) from audit_export_jobs")
for w in ("A","m-readonly","fin","m-institution-a",None): print("export by",w,fx(w,{"action":"run","source":"audit_logs","justification":"Attempt for the refusal check"}),"download",fx(w,{"action":"download_url","file_path":fp}))
print("unknown source",fx("struct",{"action":"run","source":"profiles","justification":"Attempt for the refusal check"})); print("no reason",fx("struct",{"action":"run","source":"audit_logs"})); print("exports added",int(sql("select count(*) from audit_export_jobs"))-int(c))
print("valid",fx("struct",{"action":"run","source":"audit_logs","justification":"Check of the export service","module_filter":"profile"}),sql("select status,row_count,justification from audit_export_jobs order by created_at desc limit 1"))
