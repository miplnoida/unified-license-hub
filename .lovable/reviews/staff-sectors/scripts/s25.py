from s1 import *
import api
from peek import settle
N="Draft Licensing Officer Two"; W="draft-officer-two"; U=sql("select id from profiles where email='draft-officer-two@qa.olras.invalid'")
def apps(): r=api.rest(W,"GET","/rest/v1/applications?select=application_number&order=application_number"); return [x["application_number"][-1] for x in r[1]]
def lic(): return len(api.rest(W,"GET","/rest/v1/licenses?select=id")[1]), sum(1 for l in sql("select id from licenses").splitlines() if api.rpc(W,"license_case",{"_license_id":l,"_view":"internal"})[0]==200)
CFG="approval_workflows approval_steps fee_configurations form_templates form_versions sectors sub_sectors license_categories sec_roles sec_role_permissions sec_permissions services sla_configurations".split()
have=set(sql("select relname from pg_class where relnamespace='public'::regnamespace and relkind='r'").split()); CFG=[t for t in CFG if t in have]
def fpr(): return {t:sql(f"select count(*)||':'||md5(coalesce(string_agg(x::text,'' order by id),'')) from {t} x") for t in CFG}
def own(): return sql("select md5(string_agg(id::text||coalesce(applicant_id::text,'')||coalesce(filed_by::text,'')||coalesce(regulator_id::text,'')||coalesce(assigned_to::text,'')||status,'' order by id)) from applications")+sql("select md5(string_agg(id::text||coalesce(holder_id::text,'')||coalesce(regulator_id::text,'')||status,'' order by id)) from licenses")+sql("select md5(string_agg(user_id::text||role_id::text||status,'' order by id)) from sec_user_roles")+sql(f"select md5(string_agg(p::text,'' order by id)) from staff_portfolios p where user_id<>'{U}'")
def rows(): return sql(f"select s.name||' '||to_char(coalesce(ss.effective_from,p.effective_from),'MM-DD HH24:MI')||' to '||coalesce(to_char(coalesce(ss.effective_to,p.effective_to),'MM-DD HH24:MI'),'open')||case when ss.ended_at is null then '' else ' ENDED' end from staff_portfolio_scopes ss join staff_portfolios p on p.id=ss.portfolio_id join sectors s on s.id=ss.sector_id where p.user_id='{U}' order by ss.created_at").split("\n")
async def main(b):
    c0,o0=fpr(),own(); print("before any responsibility: applications",apps(),"licences (listed, case opened)",lic())
    _,page=await login(b,"struct",True); from datetime import date,timedelta
    if rows()==[""]:
        await add(page,"Real Estate",N); print("S10 current Real Estate:",rows(),"applications",apps(),"licences",lic())
        await add(page,"Banking",N,frm=str(date.today()+timedelta(1))); print("S10 future Banking:",rows(),"applications",apps(),"licences",lic())
        sh=await manage(page,"Banking"); print("  shown on screen:",[x for x in (await sh.inner_text()).split("\n") if re.search("Officer Two|plan|start|from|2026-12-25",x,re.I)][:8]); await shot(page,"S10-future")
    ids=sql(f"select ss.id from staff_portfolio_scopes ss join staff_portfolios p on p.id=ss.portfolio_id join sectors s on s.id=ss.sector_id where p.user_id='{U}' and s.name='Banking' and ss.ended_at is null"); pid=sql(f"select portfolio_id from staff_portfolio_scopes where id='{ids}'")
    print("  same record as Real Estate:",sql(f"select count(*) from staff_portfolio_scopes where portfolio_id='{pid}'"))
    sql(f"update staff_portfolio_scopes set effective_from=now()-interval '1 hour' where id='{ids}'"); sql(f"update staff_portfolios set effective_from=least(effective_from,now()-interval '1 hour') where id='{pid}'"); print("S10 start date reached (moved by hand):",apps(),lic())
    sql(f"update staff_portfolio_scopes set effective_to=now()-interval '1 minute' where id='{ids}'"); print("S10 end date passed (moved by hand):",rows(),apps(),lic())
    sh=await manage(page,"Banking"); print("  expired person still listed as responsible:",await sh.get_by_text(N,exact=True).count()); await shot(page,"S10-expired")
    sh=await manage(page,"Real Estate"); await sh.locator("div.rounded-md.border").filter(has_text=N).get_by_role("button",name="Remove",exact=True).click(); a=page.get_by_role("alertdialog"); await settle(page); print("S11 confirmation:",(await a.inner_text()).replace("\n","|")[:420]); await shot(page,"S11-confirm"); await a.get_by_role("button",name="End responsibility").click(); await toast(page,"Sector responsibilities ended"); print("S11 last one removed:",rows(),"applications",apps(),"licences",lic())
    _,o=await login(b,W,True); m=o.locator("main"); await o.goto(BASE+"/applications"); await settle(o); print("S11 officer's own list:",(await m.inner_text()).replace("\n","|")[:420]); await shot(o,"S11-officer")
    A=sql("select id from applications where application_number='APP-2026-000002'"); await o.goto(BASE+f"/applications/{A}"); await settle(o); print("S11 opening an application by address:",(await m.inner_text()).replace("\n","|")[:200])
    await page.reload(); await page.wait_for_timeout(1500); sh=await manage(page,"Real Estate"); print("S12 after reload, still listed:",await sh.get_by_text(N,exact=True).count()); 
    _,ad=await login(b,"admin",True); am=ad.locator("main"); sh=await manage(ad,"Banking"); print("S12 second administrator sees under Banking:",[n for n in ("Avery Laurent","Caleb Augustin",N) if await sh.get_by_text(n,exact=True).count()]); await shot(ad,"S12-second-admin")
    print("S12 record of changes:",sql(f"select string_agg(a.action||' by '||p.email||' '||to_char(a.created_at,'HH24:MI:SS'),'; ' order by a.created_at) from audit_logs a join profiles p on p.id=a.user_id where a.entity_type like 'staff_portfolio%' and a.created_at>now()-interval '15 minutes'")[:900])
    await ad.goto(BASE+"/admin/audit-logs"); await settle(ad); t=(await am.inner_text()); print("S12 on screen:",[l for l in t.split("\n") if re.search("portfolio|responsib",l,re.I)][:6]); await shot(ad,"S12-log")
    c1,o1=fpr(),own(); print("S28 configuration unchanged:",{t:c0[t]==c1[t] for t in CFG}); print("S28 ownership, roles and other people's responsibilities unchanged:",o0==o1)
run(main)
