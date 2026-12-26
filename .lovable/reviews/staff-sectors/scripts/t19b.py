from cfg4 import *
from peek import settle
async def main(b):
    _,s=await login(b,"struct"); n=s.locator("main"); await s.goto(BASE+"/admin/audit-logs"); await settle(s)
    await n.get_by_role("row").filter(has_text="Profile updated").first.get_by_role("button").click(); d=s.get_by_role("dialog"); await expect(d).to_be_visible(); print("entry detail:",(await d.inner_text()).replace("\n","|")[:700]); await shot(s,"T19-04-A-detail"); await s.keyboard.press("Escape")
    await s.goto(BASE+"/admin/audit-export"); await settle(s); go=n.get_by_role("button",name="Run export"); print("export offered without a reason:",await go.is_enabled())
    if await go.is_enabled(): await go.click(); await s.wait_for_timeout(900); print("  ->",await toasts(s))
    await n.get_by_role("textbox").last.fill("Quarterly review of recorded changes"); 
    try:
        async with s.expect_download(timeout=20000) as dl: await go.click()
        f=await dl.value; p=await f.path(); t=open(p,encoding="utf8",errors="replace").read(); print("export file",f.suggested_filename,len(t.splitlines()),"lines; first:",t.splitlines()[0][:150])
    except Exception as e: print("no file yet:",await toasts(s),str(e)[:60])
    await settle(s); print((await n.inner_text())[-420:].replace("\n","|")); await shot(s,"T19-04-A-export")
    print("jobs",sql("select status,row_count,justification from audit_export_jobs order by created_at desc limit 2"))
    # reports on screen
    _,r=await login(b,"sup",True); m=r.locator("main"); await r.goto(BASE+"/reports"); await settle(r); await m.get_by_role("tab",name="Report Library").click(); await settle(r); await m.get_by_text("Application Status Report",exact=True).first.wait_for(); await shot(r,"T18-02-B-library"); await ctl(r)
    _,o=await login(b,"ro",True); m=o.locator("main"); await o.goto(BASE+"/reports"); await settle(o); print("read-only report actions:",[x for x in await m.get_by_role("button").all_inner_texts() if x][:12]); await shot(o,"T18-02-B-readonly")
run(main)
