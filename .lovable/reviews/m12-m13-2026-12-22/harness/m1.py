# Merge readiness: notification on the institution portal, issued reports, findings regression
from ex import *
import ex
EA="/supervision/examinations/040d2523-58a2-4b5a-a681-3b5d488c4c46"; EB="/supervision/examinations/df005f01-a68e-4648-8a70-9cd32a8d2ce2"
async def sect(name, coro):
    print(f"\n===== {name}")
    try: await coro
    except Exception as e: print("SECTION FAILED:", str(e)[:700])
async def inst_page(b,k):
    _,pg=await login(b,k)
    await pg.goto(BASE+"/entity/examination-requests",wait_until="domcontentloaded")
    c=pg.get_by_test_id("issued-examination-reports"); await expect(c).to_contain_text(re.compile(r"Issued examination reports \(\d+\)"))
    await expect(c.locator(".animate-spin")).to_have_count(0)
    main=(await pg.locator("main").inner_text()).replace("\n"," | ")
    print(f"--- {k} page:",main[:1500])
    for bad in ["Unissued","Draft report for management response","Management accepts","Confidential","revision being prepared"]:
        print(f"   contains '{bad}':", bad in main)
    for t in ["examination_reports?select=id,title,status","supervisory_finding?select=reference,title","supervisory_remediation_action?select=reference","examination_workpapers?select=id","examinations?select=reference"]:
        print("   direct read",t.split("?")[0],"->",(await api(pg,"GET","/rest/v1/"+t))[1][:160])
    await c.screenshot(path=str(SHOTS/f"m1_reports_{k}.png"))
    return pg
async def send(b):
    _,ex2=await login(b,"ex2")
    p=await show(ex2,EA,"Current step",500)
    await p.locator("div.rounded-md.border.p-3").filter(has_text="Liquidity returns reconciliation for 2026").get_by_role("button",name="Send request").click(); await tst(ex2,"issued")
async def notice(b):
    _,i3=await login(b,"inst3")
    await i3.get_by_role("button",name="Notifications").click()
    await expect(i3.get_by_text("Information request from the regulator").first).to_be_visible()
    print("inst3 bell shows: Information request from the regulator")
    await i3.screenshot(path=str(SHOTS/"m1_bell_inst3.png"))
    await i3.goto(BASE+"/notifications",wait_until="domcontentloaded")
    await expect(i3.locator("main")).to_contain_text("Information request from the regulator")
    print("inst3 notifications page:",(await i3.locator("main").inner_text()).replace("\n"," | ")[:500])
    _,i2=await login(b,"inst2"); await i2.goto(BASE+"/notifications",wait_until="domcontentloaded")
    await expect(i2.locator("main")).to_contain_text(re.compile("notification",re.I))
    print("inst2 notifications page has the notice:", "Information request from the regulator" in await i2.locator("main").inner_text())
async def findings(b):
    _,ps1=await login(b,"ps1")
    rows=json.loads((await api(ps1,"GET","/rest/v1/supervisory_finding?select=id,reference,status,confidentiality&order=reference"))[1]); print("ps1 reads findings:",[(r["reference"],r["status"],r["confidentiality"]) for r in rows])
    fid=[r["id"] for r in rows if r["reference"]=="SF-PRU-2026-90001"][0]; cid=[r["id"] for r in rows if r["reference"]=="SF-PRU-2026-90002"][0]
    p=await show(ps1,EB,"Findings",900)
    p=await show(ps1,EB,"Overview",500)
    for k in ["ps1","ex2","is1","ro","pa2","oos","cv"]:
        _,pg=await login(b,k)
        f=(await api(pg,"GET","/rest/v1/supervisory_finding?select=reference&order=reference"))[1][:120]; a=(await api(pg,"GET","/rest/v1/supervisory_remediation_action?select=reference,status"))[1][:120]
        await pg.goto(BASE+f"/supervision/findings/{fid}",wait_until="domcontentloaded")
        await expect(pg.locator("main")).to_contain_text(re.compile(r"Liquidity return not reconciled|not available|Access Denied|not found|could not|permission|not authorised|does not exist",re.I))
        await expect(pg.locator("main .animate-spin")).to_have_count(0)
        t=(await pg.locator("main").inner_text()).replace("\n"," | ")
        print(f"--- {k}: findings={f} actions={a}\n    finding page: {t[:330]}\n    shows corrective action RA-2026-90001: {'RA-2026-90001' in t}")
        if k in ("ex2","pa2"):
            await pg.goto(BASE+f"/supervision/findings/{cid}",wait_until="domcontentloaded")
            await expect(pg.locator("main")).to_contain_text(re.compile(r"Confidential governance|not available|Access Denied|not found|could not|permission|not authorised|does not exist",re.I))
            print(f"    confidential finding page: {(await pg.locator('main').inner_text()).replace(chr(10),' | ')[:200]}")
        if k=="oos":
            print("    oos cancel examination:",(await api(pg,"POST","/rest/v1/rpc/examination_transition_stage",{"_examination_id":EA.split('/')[-1],"_to_stage":"cancelled","_notes":"x"}))[1][:160])
        await pg.context.close()
async def main(b):
    if "send" in sys.argv: await sect("send request (ex2, on screen)", send(b))
    if "notice" in sys.argv: await sect("institution notice", notice(b))
    if "reports" in sys.argv:
        for k in ["inst3","inst2","inst1"]: await sect(f"issued reports {k}", inst_page(b,k))
    if "findings" in sys.argv: await sect("findings regression", findings(b))
asyncio.run(run(main))
