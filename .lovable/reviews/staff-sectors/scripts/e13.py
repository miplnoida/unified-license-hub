from lib import *
from api import rpc,rest,sql
from peek import settle
A="Soufriere Credit Services Ltd"; PU=open("/tmp/ss/plan_url").read()
async def tst(p,want=None):
    t=p.locator("[data-sonner-toast]"); t=t.filter(has_text=re.compile(want)) if want else t
    t=t.last; await expect(t).to_be_visible(); s=(await t.inner_text()).replace("\n"," "); print("  toast:",s); return s
async def show(page,url,tab="Current step",n=1500):
    await page.goto(BASE+url); await expect(page.get_by_role("tab",name="Current step")).to_be_visible()
    v=page.get_by_role("button",name="View full examination workspace")
    if await v.count(): await v.click()
    await page.get_by_role("tab",name=tab,exact=True).click(); p=page.get_by_role("tabpanel",name=tab,exact=True); await expect(p).to_be_visible(); await expect(p.locator(".animate-spin")).to_have_count(0); await page.wait_for_timeout(400)
    if n: print(f"[{tab}]",(await p.inner_text()).replace("\n"," | ")[:n]); print("   buttons:",[x for x in await p.get_by_role("button").all_inner_texts() if x.strip()])
    return p
if __name__=="__main__":
    async def main(b):
        if "open" in sys.argv:
            _,s=await login(b,"m-supervisor"); await s.goto(BASE+PU); await s.get_by_role("button",name=f"Open examination for {A}").click(); d=s.get_by_role("dialog"); await expect(d).to_be_visible()
            await d.get_by_role("button",name="Confirm").click(); await tst(s); cb=d.get_by_role("combobox",name="Lead examiner"); await cb.click(); print("lead examiners offered:",await s.get_by_role("option").all_inner_texts()); await s.get_by_role("option",name=sql(f"select full_name from profiles p join auth.users u using(id) where u.email='{E['m-examiner']}'"),exact=True).click()
            for l,v in(("Period under review from","2028-01-01"),("Period under review to","2028-12-31"),("Planned start","2029-02-05"),("Planned end","2029-02-23")): await d.get_by_role("textbox",name=l).fill(v)
            await d.get_by_role("button",name="Confirm").click(); await expect(s).to_have_url(re.compile(r"/supervision/examinations/[0-9a-f-]{36}"),timeout=30000); open("/tmp/ss/exam_url","w").write(s.url.replace(BASE,"").split("?")[0]); print("exam",s.url)
        X=open("/tmp/ss/exam_url").read(); _,x=await login(b,"m-examiner"); await show(x,X,"Team",1500); await show(x,X,"Current step",1500); await shot(x,"T13-02-team")
    run(main)
