from s1 import *
from peek import settle
import api
P,VF,SO=[sql(f"select id from licensees where name='{n}'") for n in("Piton Commercial Bank Ltd","Vieux Fort Credit Union Ltd","Soufriere Credit Services Ltd")]
AP=dict(x.split("|") for x in sql("select application_number,id from applications").splitlines()); LIC4=sql("select id from licenses where license_number='LIC-2026-000004'")
INT=["/applications/queue","/licenses","/entities",f"/entities/{P}/360",f"/entities/{VF}","/enforcement","/inspections","/returns/queue","/fpa","/complaints","/prudential","/my-work","/reports","/admin","/admin/users","/settings",f"/licenses/{LIC4}",f"/applications/{AP['APP-2026-000006']}","/documents/registry"]
EXT=["/entity/profile","/entity/returns","/entity/supervisory-actions","/licensee-services"]
async def main(b):
    for w,rs in (("m-institution-a",EXT+INT),("m-institution-c",EXT+INT[:5]+INT[16:18]),("h.marquis@qa.olras.invalid",EXT+INT),("ro",EXT+["/admin/users","/settings","/applications",f"/applications/{AP['APP-2026-000006']}",f"/licenses/{LIC4}","/enforcement"]),("C",EXT+["/admin/users","/settings","/applications",f"/licenses/{LIC4}","/fpa","/enforcement"]),("fin",EXT[:2]+["/payments","/applications","/licenses","/fpa","/admin/users","/enforcement"]),("other",EXT[:2]+["/applications",f"/applications/{AP['APP-2026-000006']}",f"/licenses/{LIC4}","/admin/users"])):
        _,p=await login(b,w,True); print("=====",w)
        for r in rs:
            await p.goto(BASE+r); await settle(p); m=p.locator("main").first
            t=(await (m if await p.locator("main").count() else p.locator("body")).inner_text()).replace("\n","|"); t=re.sub(r"\|+","|",t)
            leak=[n for n in ("Piton Commercial Bank","Vieux Fort","Laborie","Rodney Bay","Soufriere","Gros Islet") if n in t]
            print(f"{r[:46]:46} -> {p.url.replace(BASE,'')[:40]:40} {'REFUSED' if re.search('Access Denied|Not available for your account|not found|not authori|only for|do not have|t have (access|permission)',t,re.I) else 'OPEN   '} names {leak} :: {t[:170]}")
            if r in rs[:3] or "REFUSED" and r==rs[-1]: await shot(p,"S26-"+re.sub('[^a-z0-9]','-',(w+r).lower())[:60])
        await p.context.close()
run(main)
