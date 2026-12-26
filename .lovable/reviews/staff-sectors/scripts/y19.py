from cfg4 import *
from peek import settle
import api
q=lambda s: sql(s)
V='00000000-0000-4000-8000-0000000014b3'; S1='00000000-0000-4000-8000-0000000014b1'
async def main(b):
    _,p=await login(b,"m-institution-a",True); m=p.locator("body")
    own=q("select id from licenses where license_number='LIC-2026-001401'"); oth=q("select id from licenses where license_number='LIC-2026-001403'"); fil=q("select id from return_filings order by created_at limit 1")
    for r in (f"/licenses/{own}",f"/licenses/{oth}",f"/entities/{V}",f"/entity/returns/{fil}",f"/returns/filings/{fil}","/applications","/post-license/new","/admin/employees","/licensing/applications","/supervision/plans","/finance/payments","/complaints","/enforcement","/fpa","/admin/audit-logs","/entity/profile"):
        await p.goto(BASE+r); await settle(p); t=re.sub("\\s*\\n\\s*"," | ",await (p.locator("main").first if await p.locator("main").count() else m).inner_text()); print("==",r,"->",p.url.replace(BASE,""),"::",t[:230])
        if r in(f"/licenses/{oth}",f"/licenses/{own}","/admin/employees",f"/entity/returns/{fil}"): await shot(p,"T07-07-A-"+re.sub("[^a-z]+","-",r)[:14]+("own" if r.endswith(own) else ""))
    for t,f in (("licenses","select=license_number"),("licensees","select=name"),("return_filings","select=filing_reference"),("correspondence_threads","select=subject"),("applications","select=application_number"),("payments","select=id"),("complaints","select=complaint_number"),("examinations","select=reference"),("enforcement_actions","select=id"),("entity_user_memberships","select=entity_id"),("profiles","select=email"),("audit_logs","select=id"),("licenses",f"id=eq.{oth}&select=license_number"),("return_filings",f"id=eq.{fil}&select=id")): s,r=api.rest("m-institution-a","GET",f"/rest/v1/{t}?{f}"); print(t,f[:12],s,len(r) if isinstance(r,list) else r, r[:3] if isinstance(r,list) else "")
run(main)
