from e13 import *
from w19 import mw
F=open("/tmp/ss/finding_url").read(); FID=F.split("/")[-1]
async def ftab(p,t):
    await p.goto(BASE+F); await settle(p); b=p.get_by_role("tab",name=re.compile("^"+t)); await b.click(); await settle(p); return p.get_by_role("tabpanel")
async def life(p,label,why,send=True):
    q=await ftab(p,"Closure"); await q.get_by_role("button",name=label).first.click(); d=p.get_by_role("dialog"); await expect(d).to_be_visible(); 
    if why is not None: await d.locator("textarea").first.fill(why)
    b=d.get_by_role("button",name=re.compile("Record decision|Confirm")).last
    if not await b.is_enabled(): print("  button disabled"); await p.keyboard.press("Escape"); return
    await b.click(); await p.wait_for_timeout(1200); print("  ",await toasts(p),"dialog open",await d.count())
async def main(b):
    _,t=await login(b,"m-supervisor2")
    if "go" in sys.argv:
        _,x=await login(b,"m-examiner"); q=await ftab(x,"Closure"); await q.get_by_role("combobox").first.click(); print("owners offered",await x.get_by_role("option").all_inner_texts()); await x.get_by_role("option",name=re.compile("Tessa Polius")).click(); await q.get_by_role("button",name="Assign",exact=True).click(); await x.wait_for_timeout(1000); print(await toasts(x))
        print("send for review without a reason:"); await life(x,"Send for review",""); print("send for review:"); await life(x,"Send for review","Evidence in working paper WP-001 supports the finding; ready for supervisory review.")
        q=await ftab(x,"Closure"); print("author's options now:",[k for k in await q.get_by_role("button").all_inner_texts()])
        q=await ftab(t,"Closure"); print("supervisor's options:",[k for k in await q.get_by_role("button").all_inner_texts()]); await life(t,"Issue","Finding reviewed against the working paper and issued to the institution.")
    q=await ftab(t,"Closure"); print((await q.inner_text()).replace("\n"," | ")[:1500]); print([x for x in await q.get_by_role("button").all_inner_texts()]); await shot(t,"T14-04-B-closure-not-offered")
    st=lambda: sql(f"select md5(f::text) from supervisory_finding f where id='{FID}'"); S=st()
    def q(l,w,st_,why="Closure attempted for the check"): r=rpc(w,"supervisory_finding_lifecycle",{"_finding_id":FID,"_to_status":st_,"_rationale":why}); print(f"{l:44} {str(w):16} {r[0]} {(r[1].get('message') if isinstance(r[1],dict) else str(r[1]))}"[:230])
    for s in("CLOSED","VERIFIED","ISSUED"): q("skip to "+s,"m-supervisor2",s)
    for w in("m-examiner","m-outofscope","m-readonly","ro","fin","A","m-institution-a","m-institution-b","m-enforcement",None): q("close",w,"CLOSED")
    print("direct write",[(w,rest(w,"PATCH",f"/rest/v1/supervisory_finding?id=eq.{FID}",{"status":"CLOSED"},"return=representation")[:2]) for w in("m-supervisor2","m-examiner","m-outofscope","m-readonly","m-institution-a")]); print("NOTHING CHANGED",S==st())
if __name__=="__main__": run(main)
