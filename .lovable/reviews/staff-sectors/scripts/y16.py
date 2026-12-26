from e13 import *
import api
V=os.environ.get('V','00000000-0000-4000-8000-0000000014b3')
SEC=["Licences","Market conduct","Examinations","Prudential","Supervision"]
async def main(b):
    if sql(f"select count(*) from conduct_investigations where licensee_id='{V}'")=="0":
        _,s=await login(b,"m-conduct-other"); await s.goto(BASE+"/conduct/investigations"); await settle(s); await s.get_by_role("button",name="Open investigation").click(); d=s.get_by_role("dialog"); await d.get_by_role("combobox",name="Entity").click(); print("entities offered:",await s.get_by_role("option").all_inner_texts()); await s.get_by_role("option",name=re.compile("Vieux")).click()
        await d.get_by_role("textbox").first.fill("Members report delayed loan statements in November 2026"); await d.get_by_role("textbox").last.fill("2027-03-31"); await d.get_by_role("button",name="Open investigation").click(); await s.wait_for_timeout(2500); print(await toasts(s))
    for w in sys.argv[1:]:
        _,p=await login(b,w,True); m=p.locator("main"); await p.goto(BASE+f"/entities/{V}"); await settle(p); t=(await m.inner_text()).replace("\n"," | "); print("==",w,t[60:900]); await shot(p,"T03-06-A-overview-"+V[-3:]+"-"+w)
        for x in SEC:
            l=m.get_by_role("button",name=x,exact=True).or_(m.get_by_role("link",name=x,exact=True)).or_(m.get_by_text(x,exact=True)).first
            if not await l.count(): print(x,"not offered"); continue
            await l.click(); await settle(p); u=p.url.replace(BASE,""); t=(await m.inner_text()).replace("\n"," | "); i=t.rfind("Correspondence |"); print("--",x,u,V in u,t[i+95:i+560]); await shot(p,"T03-06-A-"+V[-3:]+"-"+x.replace(" ","-")+"-"+w); L=[h for h in await m.locator("a").evaluate_all("a=>a.map(x=>x.getAttribute('href'))") if h and re.search("license|investig|filing|examin|return",h)]; print("   links",sorted(set(L))[:8])
run(main)
