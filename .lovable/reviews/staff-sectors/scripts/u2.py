from o1 import *
U=sql("select id from auth.users where email='draft-officer-two@qa.olras.invalid'")
held=lambda: sql(f"select string_agg(r.name,', ' order by r.name) from sec_user_roles s join sec_roles r on r.id=s.role_id where s.user_id='{U}' and s.status='active'")
async def roles(p,change,shotname):
    m=p.locator("main"); await p.goto(BASE+"/admin/users",wait_until="domcontentloaded"); await ready(p); await m.get_by_placeholder(re.compile("Search by name")).fill("Draft Licensing Officer Two"); await p.wait_for_timeout(800)
    await m.get_by_role("row").filter(has_text="draft-officer-two").get_by_role("button",name="Row actions").click(); await p.get_by_role("menuitem",name=re.compile("Role",re.I)).first.click(); d=p.get_by_role("dialog").last; await p.wait_for_timeout(1500)
    if change=="look": print([await b.inner_text() for b in await d.get_by_role("button").all()], (await d.inner_text())[:400]); return
    n,on=change; cb=d.get_by_role("checkbox",name=n,exact=True).first; await cb.scroll_into_view_if_needed()
    print(n,"selectable:",await cb.is_enabled())
    if not await cb.is_enabled(): return await shot(p,shotname)
    await (cb.check() if on else cb.uncheck()); await d.get_by_role("button",name=re.compile("Save|Update|Assign")).last.click(); await p.wait_for_timeout(1500)
    q=p.locator(".swal2-popup,[role=alertdialog]")
    if await q.count(): await q.last.get_by_role("button").filter(has_text=re.compile("Yes|Confirm|Save|Assign")).last.click()
    await p.wait_for_timeout(2500); print("toast",await toasts(p),"| held:",held()); await shot(p,shotname); await p.reload(wait_until="domcontentloaded")
async def reach(b,label):
    c,p=await login(b,"draft-officer-two",fresh=True); await p.goto(BASE+"/fit-proper",wait_until="domcontentloaded"); await p.wait_for_timeout(3500); print(label,"| screen denied:",await p.get_by_text("Access Denied").count(),"| server search:",rpc("draft-officer-two","fp_application_search",{"_q":"APP-2026"})[0]); await shot(p,"T02-05-"+label.replace(" ","-")); await c.close()
async def main(b):
    print("before:",held()); await reach(b,"before role")
    c,p=await login(b,"struct"); await roles(p,"look",""); await p.keyboard.press("Escape")
    await roles(p,("Fit & Proper Officer",True),"T02-05-A-assigned"); await reach(b,"after role")
    await roles(p,("Approver/Decision-Maker",True),"T02-05-B-protected")
    await roles(p,("Fit & Proper Officer",False),"T02-05-A-removed"); await reach(b,"after removal")
    print(sql("select action,entity_type,created_at,user_id from audit_logs where (action ilike '%role%') order by created_at desc limit 4"))
run(main)
