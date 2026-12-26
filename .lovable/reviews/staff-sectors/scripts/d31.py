from cfg4 import *
from peek import settle
import api
D=dict(l.split("|") for l in sql("select document_reference,id from document_groups").splitlines())
def nd(w): return sql(f"select count(*) from audit_logs where action ~* 'download|document' and created_at>now()-interval '10 minutes'")
async def main(b):
    for w in ("doc","doc-other"):
        _,s=await login(b,w,True); n=s.locator("main"); await s.goto(BASE+"/documents/registry"); await settle(s)
        x=await n.inner_text(); print("==",w,"register shows",sorted(set(re.findall(r"DOC-2026-\d+",x))))
        for q in ("DOC-2026-000003","articles","nothing-like-this"):
            await n.get_by_placeholder("Name or reference").fill(q); await n.get_by_role("button",name="Search",exact=True).or_(n.locator("button:has(svg.lucide-search)")).first.click(); await settle(s); print("  search",q,"->",sorted(set(re.findall(r"DOC-2026-\d+",await n.inner_text()))))
        await shot(s,"T17-03-A-register-"+w)
        for ref in ("DOC-2026-000003","DOC-2026-000006"):
            await s.goto(BASE+"/documents/registry/"+D[ref]); await settle(s); y=(await n.inner_text()).replace("\n"," | "); print("  open",ref,y[:260]); await shot(s,f"T17-03-A-{ref}-{w}")
            v=n.get_by_role("tab",name=re.compile("Version",re.I))
            if await v.count(): await v.first.click(); await s.wait_for_timeout(700)
            dl=n.get_by_role("button",name=re.compile("Download version"))
            if await dl.count():
                try:
                    async with s.expect_download(timeout=12000) as pp: await dl.first.click()
                    pg=await pp.value; pth=await pg.path(); print("  downloaded",ref,pg.suggested_filename,os.path.getsize(pth),"bytes")
                except Exception:
                    print("  after click",await toasts(s),(await s.locator("body").inner_text())[-200:].replace("\n"," ") if False else "")
            else: print("  no download offered")
    for w in ("A","B","other","m-readonly","fin","m-institution-a","h.marquis@qa.olras.invalid"):
        _,s=await login(b,w); n=s.locator("main"); await s.goto(BASE+"/documents/registry"); await settle(s); print("==",w,"register page:",(await n.inner_text() if await n.count() else await s.locator("body").inner_text()).replace("\n"," | ")[:170])
run(main)
