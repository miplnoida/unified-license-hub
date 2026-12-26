from cfg4 import *
from peek import settle
import api
async def main(b):
    _,s=await login(b,"struct"); n=s.locator("main"); await s.goto(BASE+"/admin/audit-logs"); await settle(s)
    await n.get_by_role("row").filter(has_text="Profile updated").first.get_by_role("button").click(); d=s.get_by_role("dialog"); await d.get_by_text("Advanced details (raw JSON)").click(); await s.wait_for_timeout(600); print("entry detail:",(await d.inner_text()).replace("\n","|")[:900]); await shot(s,"T19-04-A-detail"); await s.keyboard.press("Escape")
    await s.goto(BASE+"/admin/audit-export"); await settle(s); c=sql("select count(*) from audit_export_jobs"); await n.get_by_role("button",name="Run export").click(); await expect(s.get_by_text(re.compile("justification of at least",re.I)).first).to_be_visible(); print("empty reason refused; exports added",int(sql("select count(*) from audit_export_jobs"))-int(c)); await shot(s,"T19-04-B-reason")
    async with s.expect_download(timeout=20000) as dl: await n.get_by_role("button",name="CSV").first.click()
    f=await dl.value; t=open(await f.path(),encoding="utf8",errors="replace").read(); print("downloaded",f.suggested_filename,len(t),"characters;",t.splitlines()[0][:140])
    _,a=await login(b,"admin",True); m=a.locator("main"); await a.goto(BASE+"/admin/audit-export"); await settle(a); print("next role sees the export:", "Quarterly review of recorded changes" in await m.inner_text())
    _,r=await login(b,"sup"); m=r.locator("main"); await r.goto(BASE+"/reports"); await settle(r); await m.get_by_role("tab",name="Report Library").click(); await m.get_by_role("button",name="Generate").first.click(); await settle(r); print("report screen:",r.url.replace(BASE,"")); 
    dd=r.get_by_role("dialog"); x=(await (dd if await dd.count() else m).inner_text()).replace("\n","|"); print(x[:900]); await ctl(r,dd if await dd.count() else None)
run(main)
def fx(w,body):
    rq=api.urllib.request.Request("http://127.0.0.1:8001/functions/v1/audit-export",data=json.dumps(body).encode(),headers={"apikey":os.environ["SUPABASE_ANON_KEY"],"Authorization":"Bearer "+(api.tok(w) if w else os.environ["SUPABASE_ANON_KEY"]),"Content-Type":"application/json"},method="POST")
    try: r=api.urllib.request.urlopen(rq); return r.status,r.read().decode()[:130]
    except api.urllib.error.HTTPError as e: return e.code,e.read().decode()[:130]
fp=sql("select file_path from audit_export_jobs where file_path is not null order by created_at desc limit 1"); c=sql("select count(*) from audit_export_jobs")
for w in ("A","m-readonly","fin","m-institution-a",None): print("export by",w,fx(w,{"action":"run","source":"audit_logs","justification":"Attempt for the refusal check"}),"download",fx(w,{"action":"download_url","file_path":fp}))
print("unknown source",fx("struct",{"action":"run","source":"profiles","justification":"Attempt for the refusal check"})); print("no reason",fx("struct",{"action":"run","source":"audit_logs"})); print("exports added",int(sql("select count(*) from audit_export_jobs"))-int(c))
