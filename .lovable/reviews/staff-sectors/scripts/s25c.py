from s1 import *
from peek import settle
N="Draft Licensing Officer Two"
H=lambda: sql("select md5(coalesce((select string_agg(p::text,'' order by id) from staff_portfolios p),'')||coalesce((select string_agg(s::text,'' order by id) from staff_portfolio_scopes s),'')||(select string_agg(u::text,'' order by id) from sec_user_roles u))")
async def main(b):
    h=H()
    print("== people without the right open the page by its address")
    for w in ("A","ro","sup","app","fin","aud","m-institution-a","h.marquis@qa.olras.invalid"):
        _,p=await login(b,w); await p.goto(BASE+"/admin/operating-structure"); await settle(p); t=(await p.locator("body").inner_text()).replace("\n","|")
        m=(await p.locator("main").first.inner_text()).replace("\n","|") if await p.locator("main").count() else t
        print(f"{w[:28]:28} {p.url.replace(BASE,'')} menu entry:{'Operating Structure' in t} :: {m[:170]}"); await shot(p,"S25-page-"+re.sub("[^a-z0-9]","-",w.lower())[:20]); await p.context.close()
    print("== the administrator's own refusals on screen")
    _,p=await login(b,"struct",True)
    async def dlg(sector,person,to=None,frm=None,pick=True):
        sh=await manage(p,sector); await sh.get_by_role("button",name="+ Add supporting staff").click(); d=p.get_by_role("dialog",name="Add supporting staff"); await d.get_by_role("combobox").first.click()
        o=p.get_by_role("option",name=person,exact=True); await expect(p.get_by_role("option").first).to_be_visible(); n=await o.count()
        if not n: await p.keyboard.press("Escape"); return d,False
        await o.first.click()
        if pick: await d.get_by_role("checkbox",name=LIC).click()
        if frm or to:
            await d.get_by_role("button",name=re.compile("Advanced")).click()
            if frm: await d.locator("input[type=date]").nth(0).fill(frm)
            if to: await d.locator("input[type=date]").nth(1).fill(to)
        return d,True
    names={k:sql(f"select full_name from profiles where email='{E[v]}'") for k,v in dict(self="struct",other="other",inst="m-institution-a").items()}; print(names)
    d,ok=await dlg("Insurance",N,pick=False); print("no area of work picked: Add button usable:",await d.get_by_role("button",name="Add",exact=True).is_enabled()); await shot(p,"S25-no-area")
    for l,person,kw in (("ends before it starts",N,dict(frm="2027-02-01",to="2027-01-01")),("their own responsibility",names["self"],{}),("officer of another regulator",names["other"],{}),("institution user",names["inst"],{})):
        d,ok=await dlg("Insurance",person,**kw)
        if not ok: print(f"{l}: not offered in the list"); await shot(p,"S25-"+l.replace(" ","-")); continue
        await d.get_by_role("button",name="Add",exact=True).click(); await expect(p.locator("[data-sonner-toast]").first).to_be_visible(); print(f"{l}:",await toasts(p)); await shot(p,"S25-"+l.replace(" ","-"))
    print("NOTHING CHANGED",h==H())
run(main)
