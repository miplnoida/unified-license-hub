from lib import *
APP={n:sql(f"select id from applications where application_number='APP-2026-00000{n}'") for n in (1,2,3,4,5,6,7,8)}
async def opena(page,n,tab=None):
    await page.goto(BASE+f"/applications/{APP[n]}"+(f"?tab={tab}" if tab else ""),wait_until="domcontentloaded"); await ready(page); await page.wait_for_timeout(2000)
async def act(page,n,label,remark,name=""):
    await opena(page,n); m=page.locator("main"); btn=m.get_by_role("button",name=re.compile("^"+label+"( Remarks required)?$")); await expect(btn).to_be_visible()
    await m.get_by_placeholder(re.compile("Required for")).fill(remark); calls=[]
    page.on("request",lambda r: ("functions/v1" in r.url or "rpc/perform" in r.url or "rpc/workflow" in r.url) and "notif" not in r.url and calls.append((r.url.split("8001")[-1][:90],(r.post_data or "")[:400])))
    await btn.click(); await page.wait_for_timeout(1000); d=page.locator(".swal2-popup,[role=alertdialog],[role=dialog]")
    if await d.count():
        print("ask:",(await d.first.inner_text())[:260].replace("\n"," | ")); await d.first.get_by_role("button").filter(has_text=re.compile("Confirm|Yes|Approve|Return|Submit|Continue|Send|Reject",re.I)).last.click()
    try: await page.wait_for_function("()=>document.querySelectorAll('[data-sonner-toast]').length>0",timeout=30000)
    except Exception: print("no toast")
    print(label,"->",await toasts(page)); await page.wait_for_timeout(1500); await shot(page,name or f"act-{n}-{label.split()[0]}")
    print("calls",[c for c in calls if "action" in c[0] or "workflow" in c[0]][:2])
    print("state:",sql(f"select a.application_number,a.status,i.status,s.name from applications a join workflow_instances i on i.entity_id=a.id left join approval_steps s on s.id=i.current_step_id where a.id='{APP[n]}' order by i.created_at desc limit 1"))
async def main(b):
    c,p=await login(b,sys.argv[1]); await opena(p,int(sys.argv[2])); await ctl(p); await shot(p,"look")
    s=await p.locator("main").aria_snapshot(); i=s.find("Pending Action"); print(s[max(0,i-1200):i+3000] if i>0 else "no pending action")
if __name__=="__main__": run(main)
