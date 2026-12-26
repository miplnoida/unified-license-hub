from s1 import *
import api
from peek import settle
from datetime import date,timedelta
N="Draft Licensing Officer Two"; W="draft-officer-two"; U=sql("select id from profiles where email='draft-officer-two@qa.olras.invalid'"); D=str(date.today()+timedelta(1))
def apps(): r=api.rest(W,"GET","/rest/v1/applications?select=application_number"); return len(r[1])
def rows(): return sql(f"select s.name||' '||ss.effective_from||' -> '||coalesce(ss.effective_to::text,'open')||' ended '||coalesce(ss.ended_at::text,'no') from staff_portfolio_scopes ss join staff_portfolios sp on sp.id=ss.portfolio_id join sectors s on s.id=ss.sector_id where sp.user_id='{U}' order by ss.created_at")
async def main(b):
    _,p=await login(b,"struct",True); print("before",apps())
    if sql(f"select count(*) from staff_portfolio_scopes ss join staff_portfolios sp on sp.id=ss.portfolio_id where sp.user_id='{U}' and ss.ended_at is null and ss.effective_from>now()")=="0": await add(p,"Banking",N,frm=D)
    print("rows\n"+rows(),"\napplications he can read:",apps())
    await p.goto(BASE+"/admin/operating-structure"); await p.get_by_role("tab",name="People & Responsibilities",exact=True).click()
    await p.get_by_placeholder("Search staff").fill(N); await p.locator("main").get_by_role("button",name=re.compile(N)).click(); await expect(p.locator("main").get_by_text(re.compile("future",re.I)).first).to_be_visible(); await settle(p)
    t=await p.locator("main").inner_text(); print(t[t.find("RESPONS") if "RESPONS" in t else t.find("Responsibilities\n"):][:900]); await shot(p,"S10-planned-people")
    # same area again with other dates -> clear refusal
    h=rows(); 
    try: await add(p,"Banking",N,frm=D,expect_toast="already holds")
    finally: print("add again:",await toasts(p),"unchanged",h==rows())
    await shot(p,"S10-planned-again")
    # the officer on screen
    _,o=await login(b,W,True); await o.goto(BASE+"/applications"); await settle(o); print("officer before the start date:",(await o.locator("main").inner_text()).replace("\n","|")[:260]); await shot(o,"S10-officer-before-start")
run(main)
