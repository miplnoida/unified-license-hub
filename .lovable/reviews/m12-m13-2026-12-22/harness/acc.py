# Final acceptance: released reports for institutions, findings on the institution overview and in the findings report
import sys; sys.path.insert(0,'/tmp/browser/m1213acc')
from lib import *
MER="MERIDIAN"; 
async def rpc(pg,fn,body): return await api(pg,"POST","/rest/v1/rpc/"+fn,body)
async def inst(b,k):
    _,pg=await login(b,k)
    await pg.goto(BASE+"/entity/examination-requests",wait_until="domcontentloaded")
    c=pg.get_by_test_id("issued-examination-reports"); await expect(c).to_contain_text(re.compile(r"Issued examination reports \(\d+\)"))
    await expect(c.locator(".animate-spin")).to_have_count(0)
    t=(await c.inner_text()).replace("\n"," | "); print(f"--- {k} card: {t[:900]}")
    for s in ["Draft report for management response","For management response","Final report - 2025 off-site review of Meridian","Final report - 2025 targeted examination of Coral Harbour","revision being prepared","Unissued revision text","Management accepts","Confidential"]:
        print(f"   [{k}] shows '{s}':", s in t)
    r=json.loads((await rpc(pg,"entity_examination_released_reports",{}))[1]); print(f"   [{k}] routine rows:",[(x["examination_reference"],x["entity_name"],x["report_type"],x["version"],x["title"]) for x in r]); print(f"   [{k}] routine keys:",sorted(r[0].keys()) if r else [])
    for t2 in ["examination_reports?select=id,title,status","supervisory_finding?select=reference","supervisory_remediation_action?select=reference","examination_findings?select=reference","examination_workpapers?select=id","examinations?select=reference","examination_events?select=id"]:
        print(f"   [{k}] direct read",t2.split("?")[0],"->",(await api(pg,"GET","/rest/v1/"+t2))[1][:120])
    await c.screenshot(path=str(SHOTS/f"acc_reports_{k}.png")); await pg.context.close()
async def officer(b,k,mid,cid):
    _,pg=await login(b,k)
    print(f"--- {k}")
    for nm,eid in (("Meridian",mid),("Coral",cid)):
        s,o=await rpc(pg,"entity360_overview",{"_entity_id":eid})
        try: j=json.loads(o); ex=j.get("examinations","(no examinations block)") if isinstance(j,dict) else j
        except Exception: ex=o[:200]
        print(f"   overview {nm}: {s} examinations={ex}")
        s,o=await rpc(pg,"entity360_section",{"_entity_id":eid,"_section":"examinations","_as_of":None,"_limit":20,"_offset":0}); print(f"   section {nm}: {s} {o[:260]}")
        s,o=await rpc(pg,"entity_supervisory_360",{"_entity_id":eid})
        try:
            j=json.loads(o); print(f"   supervisory360 {nm}: {s}",[(d.get('domain_code'),d.get('open_findings'),[f['reference'] for f in d.get('findings',[])]) for d in j.get('domains',[])] if isinstance(j,dict) and 'domains' in j else o[:200], "summary open:", (j.get('summary') or {}).get('open_findings') if isinstance(j,dict) else None)
        except Exception: print(f"   supervisory360 {nm}: {s} {o[:200]}")
    print("   findings:",(await api(pg,"GET","/rest/v1/supervisory_finding?select=reference,status,confidentiality&order=reference"))[1][:200])
    print("   actions:",(await api(pg,"GET","/rest/v1/supervisory_remediation_action?select=reference"))[1][:120])
    print("   legacy findings:",(await api(pg,"GET","/rest/v1/examination_findings?select=reference"))[1][:120])
    s,o=await api(pg,"POST","/functions/v1/generate-report",{"reportSlug":"sup-exam-findings","source":"examination_findings","filters":{},"defaultColumns":['reference','entity_name','title','category','severity','status','target_date','closed_at'],"mode":"preview"})
    try:
        j=json.loads(o); print(f"   findings report: {s} ok={j.get('ok',True)} error={j.get('error')} rows=",[(r.get('reference'),r.get('entity_name'),r.get('remediation_state')) for r in j.get('rows',[])])
    except Exception: print(f"   findings report: {s} {o[:300]}")
    if k in ("ps1","ro","oos"):
        await pg.goto(BASE+f"/entities/{mid}",wait_until="domcontentloaded")
        m=pg.locator("main"); await expect(m).to_contain_text(re.compile(r"Meridian|Access|not available|denied|permission",re.I))
        await expect(m.locator(".animate-spin")).to_have_count(0)
        t=(await m.inner_text()).replace("\n"," | "); i=t.find("Examinations"); print(f"   overview page ({pg.url.split('8080')[1]}): {t[:260]} ... {t[max(0,i-20):i+220] if i>=0 else '(no Examinations tile)'}")
        await pg.screenshot(path=str(SHOTS/f"acc_overview_{k}.png"))
    await pg.context.close()
async def main(b):
    ids=json.loads(open('/tmp/browser/m1213acc/ids.json').read())
    if "inst" in sys.argv:
        for k in ["inst3","inst2","inst1"]:
            try: await inst(b,k)
            except Exception as e: print("SECTION FAILED",k,str(e)[:600])
    if "off" in sys.argv:
        for k in ["ps1","ex2","ro","oos","pa2","cv"]:
            try: await officer(b,k,ids["m"],ids["c"])
            except Exception as e: print("SECTION FAILED",k,str(e)[:600])
asyncio.run(run(main))
