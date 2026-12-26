from api import *
key=os.environ["SUPABASE_SERVICE_ROLE_KEY"]
def d(path):
    rq=urllib.request.Request("http://127.0.0.1:8001/rest/v1/"+path,headers={"apikey":key,"Authorization":"Bearer "+key,"Prefer":"return=minimal"},method="DELETE")
    try: urllib.request.urlopen(rq).read()
    except urllib.error.HTTPError as e: print(path[:60],e.code,e.read()[:300])
for i in range(20):
    ids=sql(f"select string_agg(id::text,',') from applications where application_number like 'PERF-{i:02d}%'")
    if ids:
        L=ids.split(",")
        for j in range(0,len(L),50): c=",".join(L[j:j+50]); d(f"workflow_instances?entity_id=in.({c})"); d(f"applications?id=in.({c})")
print(sql("select count(*) from applications"),sql("select count(*) from workflow_instances"))
