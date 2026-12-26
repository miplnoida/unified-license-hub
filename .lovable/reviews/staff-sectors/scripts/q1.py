from lib import *
APP={1:"APP-2026-000001",2:"APP-2026-000002",3:"APP-2026-000003",4:"APP-2026-000004",5:"APP-2026-000005",6:"APP-2026-000006",7:"APP-2026-000007"}
async def openq(page):
    await page.goto(BASE+"/applications/queue",wait_until="domcontentloaded"); await ready(page); await page.wait_for_timeout(1500)
async def seen(page): return re.findall("APP-2026-\\d+",await page.locator("main").inner_text())
async def assign(page,n,person,label=""):
    await openq(page); m=page.locator("main"); row=m.get_by_role("row").filter(has_text=APP[n]); await expect(row).to_have_count(1); await row.get_by_role("checkbox").check()
    b=m.get_by_role("button",name=re.compile("Triage|Assign|Bulk",re.I)); await b.first.click(); d=page.get_by_role("dialog"); await expect(d).to_be_visible(); cb=d.get_by_role("combobox").last; await page.wait_for_timeout(1200); await cb.click(); o=await page.get_by_role("option").all_inner_texts(); print(APP[n],"offered:",o)
    await page.get_by_role("option",name=re.compile("^"+person)).click()
    ta=d.get_by_role("textbox"); 
    if await ta.count(): await ta.last.fill("Allocated by workload")
    await shot(page,f"assign-{n}-{person.split()[0]}{label}"); await d.get_by_role("button",name=re.compile("Apply|Save|Assign|Update")).last.click(); await page.wait_for_timeout(2000); print("toast",await toasts(page))
    print("stored:",sql(f"select a.application_number,p.full_name,a.applicant_id=(select user_id from registrations r where r.user_id=a.applicant_id limit 1) from applications a left join profiles p on p.id=a.assigned_to where application_number='{APP[n]}'"))
async def main(b):
    for w in ("sup","A","C","B","ro","other","struct"):
        c,p=await login(b,w); await openq(p); print(w,"queue:",sorted(set(await seen(p))),"| bulk control:",await p.locator("main").get_by_role("checkbox").count(), "| ended msg:", await p.get_by_text(re.compile("responsibility for this area of work has ended")).count(),"| denied:",await p.get_by_text("Access Denied").count()); await shot(p,"queue-"+w); await c.close()
    c,p=await login(b,"sup"); await assign(p,1,"Avery"); await assign(p,2,"Caleb"); await assign(p,3,"Avery")
if __name__=="__main__": run(main)
