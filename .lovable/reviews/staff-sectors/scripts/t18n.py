import sys; sys.path.insert(0,'/tmp/ss')
from api import *
def gen(w,b):
    rq=urllib.request.Request("http://127.0.0.1:8001/functions/v1/generate-report",data=json.dumps(b).encode(),headers={"apikey":os.environ["SUPABASE_ANON_KEY"],"Authorization":"Bearer "+(tok(w) if w else os.environ["SUPABASE_ANON_KEY"]),"Content-Type":"application/json"},method="POST")
    try: r=urllib.request.urlopen(rq); return r.status,json.loads(r.read())
    except urllib.error.HTTPError as e:
        t=e.read().decode(); 
        try: return e.code,json.loads(t)
        except Exception: return e.code,{"error":t}
C=lambda: sql("select count(*) from report_runs")
def q(l,w,b):
    c=C(); s,r=gen(w,b); print(f"{l:44} {str(w)[:26]:26} {s} ok={r.get('ok')} rows={r.get('totalCount')} saved={int(C())-int(c)} {str(r.get('error') or '')[:150]}"); return r
base={"source":"applications","reportName":"Application Status Report","category":"licensing","reportSlug":"application-status","filters":{}}
print("== invalid or missing input"); 
for l,b in (("no source",{}),("unknown source",{**base,"source":"auth_users"}),("table that is not a report",{**base,"source":"payments_secret"}),("unknown field",{**base,"filters":{"no_such_field":"x"}}),("unreadable dates",{**base,"filters":{"dateFrom":"not-a-date","dateTo":"2026-99-99"}}),("end before start",{**base,"filters":{"dateFrom":"2026-12-31","dateTo":"2026-01-01"}}),("unknown column",{**base,"selectedColumns":["password"]})): q(l,"sup",{**b,"mode":"preview"})
print("== people without the right")
for w in ("fin","m-examiner","struct","m-institution-a","h.marquis@qa.olras.invalid",None): q("preview",w,{**base,"mode":"preview"})
print("== view right only: cannot save a report")
for w in ("ro","app","A","aud"): q("generate and save",w,{**base,"mode":"generate"})
print("== report log without the audit right"); q("report log","sup",{**base,"source":"report_logs","mode":"preview"})
print("== scope: each person gets only what they may read")
for w in ("sup","A","ro","other","m04-supervisor-other@qa.olras.invalid"): q("preview applications",w,{**base,"mode":"preview"})
c=C(); print("direct write to history by read-only:",rest("ro","POST","/rest/v1/report_runs",{"report_name":"x","status":"completed"})[0],"saved",int(C())-int(c))
print("== valid retry"); r=q("generate and save","sup",{**base,"mode":"generate"})
rid=(r.get("run") or {}).get("id"); print("run",rid)
for w in ("sup","A","ro","other","m04-supervisor-other@qa.olras.invalid",None): x=rest(w,"GET",f"/rest/v1/report_runs?id=eq.{rid}&select=id"); print("read the saved report",w,x[0],len(x[1]) if isinstance(x[1],list) else "")
print("audit",sql("select string_agg(distinct action,',') from audit_logs where created_at>now()-interval '5 minutes' and (entity_type ~ 'report' or action ~ 'report')"))
