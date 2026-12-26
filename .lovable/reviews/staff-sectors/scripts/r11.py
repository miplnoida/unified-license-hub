from r10 import *
async def main(b):
    _,p=await login(b,"m-institution-c"); await p.goto(BASE+F); await settle(p); m=p.locator("main"); v=V()
    await m.get_by_role("button",name="Validate",exact=True).click(); await p.wait_for_timeout(3000); print("validate:",await toasts(p)); await settle(p); t=(await m.inner_text()).replace("\n"," | "); i=t.find("WHAT IS BLOCKING"); print(t[i:i+300])
    S=lambda: sql(f"select md5((select string_agg(f::text,'') from return_filings f)||(select string_agg(w::text,'' order by id) from return_filing_versions w))"); s0=S()
    q("submit without the declaration","m-institution-c","returns_submit_filing",{"_version_id":v,"_declaration_accepted":False})
    for w in("m-institution-a","m-institution-b","h.marquis@qa.olras.invalid","ret-other","m-readonly","A","fin",None):
        q("submit",w,"returns_submit_filing",{"_version_id":v,"_declaration_accepted":True}); r=rest(w,"GET",f"/rest/v1/return_filings?id=eq.{FID}&select=id"); print("   reads filing",r[0],len(r[1]) if r[0]==200 else '',"| direct change",rest(w,"PATCH",f"/rest/v1/return_filing_versions?id=eq.{v}",{"status":"SUBMITTED"},"return=representation")[:2] if w else '')
        if "institution" not in str(w): q("approve before submission",w,"returns_review_filing",{"_version_id":v,"_action":"ACCEPT","_reason":"Attempt for the refusal check"})
    print("NOTHING CHANGED",s0==S())
    if "submit" in sys.argv:
        await m.get_by_role("button",name="Review & submit").first.click(); await p.wait_for_timeout(1500); d=p.get_by_role("dialog"); await snap(p,2500)
run(main)
