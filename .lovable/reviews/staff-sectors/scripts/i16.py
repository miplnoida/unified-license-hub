from e13 import *
C="41ca6d8e-ba24-439b-964c-6e42d695a214"; I=open("/tmp/ss/inv").read()
async def main(b):
    _,s=await login(b,"m-conduct-sup"); await s.goto(BASE+"/conduct/investigations/"+I); await settle(s)
    m=s.locator("main"); await m.get_by_role("combobox").first.click(); print("next steps:",await s.get_by_role("option").all_inner_texts()); await s.get_by_role("option",name=re.compile("Assign investigating")).click(); await settle(s)
    await m.get_by_role("combobox").nth(1).click(); print("officers offered:",await s.get_by_role("option").all_inner_texts()); await s.get_by_role("option",name=re.compile("Nadia Edward")).click()
    btn=[x for x in await m.get_by_role("button").all_inner_texts() if re.search("Record|Confirm|Apply|Submit|Assign",x)]; print(btn); await m.get_by_role("button",name=btn[-1],exact=True).last.click(); await s.wait_for_timeout(1500); print(await toasts(s)); await s.reload(); await settle(s); print((await m.inner_text()).replace("\n"," | ")[:420]); await shot(s,"T15-04-B-assigned")
    _,o=await login(b,"m-conduct-other")
    for r in("/conduct/investigations","/conduct/investigations/"+I,"/complaints","/complaints/"+C): await o.goto(BASE+r); await o.wait_for_timeout(3500); print("other regulator",r[:24],(await o.locator("main, body").first.inner_text()).replace("\n"," | ")[-170:]); 
    await shot(o,"C-01-other-regulator")
    _,p=await login(b,"m-complaints"); await p.goto(BASE+"/complaints/"+C); await settle(p); await p.get_by_role("tab",name="Case work").click(); await settle(p); print("own officer sees item:",await p.get_by_text("Scope check item").count()); await p.get_by_text("Work items",exact=True).first.scroll_into_view_if_needed(); await shot(p,"C-03-work-items")
    _,q=await login(b,"m-complaints-sup",True); await q.goto(BASE+"/complaints/"+C); await settle(q); await q.get_by_role("tab",name="Case work").click(); await settle(q); print("supervisor sees item after new sign-in:",await q.get_by_text("Scope check item").count())
run(main)
