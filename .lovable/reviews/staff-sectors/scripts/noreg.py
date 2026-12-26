from api import *
from lib import *
import uuid
key=os.environ["SUPABASE_SERVICE_ROLE_KEY"]
sec=sql("select id from sectors s where regulator_id is null and not exists(select 1 from form_templates f where f.sector_id=s.id) limit 1"); who=sql("select applicant_id from applications where application_number='APP-2026-000003'"); a=str(uuid.uuid4())
def sr(m,path,body=None):
    rq=urllib.request.Request("http://127.0.0.1:8001/rest/v1/"+path,data=json.dumps(body).encode() if body else None,headers={"apikey":key,"Authorization":"Bearer "+key,"Content-Type":"application/json"},method=m)
    try: urllib.request.urlopen(rq).read()
    except urllib.error.HTTPError as e: print(e.code,e.read()[:300])
async def main(b):
    sr("POST","applications",dict(id=a,application_number="APP-2026-NOREG",applicant_id=who,license_type="Unassigned sector licence",status="submitted",request_kind="INITIAL",submitted_at="2026-12-24T08:00:00Z",data={"sector_id":sec}))
    print("regulator:",sql(f"select regulator_id from applications where id='{a}'") or "none", sql(f"select regulator_id from application_responsibility_scope('{a}')") or "none")
    try:
        c,p=await login(b,"admin"); await p.goto(BASE+"/applications/queue"); await ready(p); n=p.get_by_text(re.compile("no regulator|without a regulator",re.I)).first; await expect(n).to_be_visible(); await n.scroll_into_view_if_needed(); await shot(p,"NOREG-admin"); print("ADMIN:",(await p.locator("main").inner_text())[:900])
        await p.goto(f"{BASE}/applications/{a}"); await expect(p.get_by_text("APP-2026-NOREG").first).to_be_visible()
        for w in("A","sup","other","ro"):
            c,p=await login(b,w); await p.goto(BASE+"/applications/queue"); await ready(p); print(w,"queue shows it:",await p.get_by_text("APP-2026-NOREG").count(), "notice:",await p.get_by_text(re.compile("no regulator|without a regulator",re.I)).count())
            await p.goto(BASE+"/applications"); await ready(p); print(w,"list:",await p.get_by_text("APP-2026-NOREG").count())
            await p.goto(f"{BASE}/applications/{a}"); await expect(p.get_by_text(re.compile("not found",re.I)).first).to_be_visible(); print(w,"direct link: not found; list read:",rest(w,"GET",f"/rest/v1/applications?id=eq.{a}&select=id"),"search:",[x['application_number'] for x in rpc(w,"application_work_queue",{"_search":"NOREG"})[1]])
    finally: sr("DELETE",f"applications?id=eq.{a}"); print("left:",sql("select count(*) from applications"))
run(main)
