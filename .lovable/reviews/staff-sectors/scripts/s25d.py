from s1 import *
from peek import settle
async def main(b):
    _,p=await login(b,"struct",True)
    # end the practice entry given to the other regulator's officer
    if sql("select count(*) from staff_portfolio_scopes ss join staff_portfolios sp on sp.id=ss.portfolio_id join profiles q on q.id=sp.user_id where q.email like 'officer-107%' and ss.ended_at is null")!="0":
        sh=await manage(p,"Insurance"); await sh.locator("div.rounded-md.border").filter(has_text="Tobias Regis").get_by_role("button",name="Remove",exact=True).click(); a=p.get_by_role("alertdialog"); await a.get_by_role("button",name="End responsibility").click(); await toast(p,"Sector responsibilities ended")
    pid=sql("select sp.id from staff_portfolios sp join profiles q on q.id=sp.user_id where q.email like 'officer-107%' and sp.status='active'"); 
    if pid: print("whole responsibility still active:",pid)
    from s25h import H
    h=H()
    for l,person,sector in (("their own responsibility","Yvette Charlemagne","Insurance"),("officer of another regulator, sector without a regulator","Tobias Regis","Pension Administration")):
        await p.goto(BASE+"/admin/operating-structure"); await add(p,sector,person,expect_toast="."); print(l,":",await toasts(p)); await shot(p,"S25-"+l.split(",")[0].replace(" ","-"))
    print("NOTHING CHANGED",h==H())
run(main)
