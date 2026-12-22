from ex import *
import ex
E=ex.setexam("exam_m"); eid=E.split("/")[-1]; EC=open("exam_c.txt").read().strip().split("?")[0]
F=open("finding_m.txt").read().strip(); fid=F.split("/")[-1]
TR2=open("thematic_url_tr2.txt").read().strip(); tid=TR2.split("/")[-1]
async def main(b):
    cur=None
    try:
        _,ps1=await login(b,"ps1"); cur=ps1
        for f in ["plan_url.txt","plan2_url.txt"]:
            U=open(f).read().strip(); await ps1.goto(BASE+U,wait_until="domcontentloaded")
            if await ps1.get_by_test_id("plan-activities").count() or True:
                await expect(ps1.locator("main")).to_contain_text(re.compile("SP-2026"))
                t=(await ps1.locator("main").inner_text()).replace("\n"," | "); i=t.find("Meridian"); print(f,"plan Meridian row:",t[max(0,i-60):i+330] if i>=0 else "no Meridian row")
        _,ex2=await login(b,"ex2"); _,inst3=await login(b,"inst3"); _,inst2=await login(b,"inst2"); _,oos=await login(b,"oos"); _,is1=await login(b,"is1")
        print("closed: ex2 adds request:",(await api(ex2,"POST","/rest/v1/examination_data_requests",{"examination_id":eid,"title":"Late request after closure","item_no":9}))[1][:140])
        print("closed: ex2 reopens:",(await api(ex2,"POST","/rest/v1/rpc/examination_transition_stage",{"_examination_id":eid,"_to_stage":"remediation"}))[1][:120])
        print("closed: ex2 edits workpaper:",(await api(ex2,"PATCH",f"/rest/v1/examination_workpapers?examination_id=eq.{eid}",{"conclusion":"Changed after closure"}))[:2])
        print("oos exam:",(await api(oos,"GET",f"/rest/v1/examinations?select=reference&id=eq.{eid}"))[1][:50],"| workpapers:",(await api(oos,"GET",f"/rest/v1/examination_workpapers?select=id&examination_id=eq.{eid}"))[1][:50],"| finding:",(await api(oos,"GET",f"/rest/v1/supervisory_finding?select=reference&id=eq.{fid}"))[1][:50])
        print("inst3 (own) issued reports:",(await api(inst3,"GET",f"/rest/v1/examination_reports?select=report_type,status,title&examination_id=eq.{eid}"))[1][:330])
        print("inst3 (own) finding:",(await api(inst3,"GET",f"/rest/v1/supervisory_finding?select=reference,status&id=eq.{fid}"))[1][:120],"| workpapers:",(await api(inst3,"GET",f"/rest/v1/examination_workpapers?select=id&examination_id=eq.{eid}"))[1][:40])
        print("inst2 (other) reports:",(await api(inst2,"GET",f"/rest/v1/examination_reports?select=id&examination_id=eq.{eid}"))[1][:50],"| finding:",(await api(inst2,"GET",f"/rest/v1/supervisory_finding?select=reference&id=eq.{fid}"))[1][:50])
        cur=is1; p=await show(is1,EC,"Overview",60); t=(await p.inner_text()).replace("\n"," "); i=t.find("Open corrective actions"); print("Coral overview as is1:",t[i:i+40])
        # plan approve button for people who cannot approve
        for k in ["pa1","ex2"]:
            _,pg=await login(b,k); cur=pg
            for f in ["plan_url.txt","plan2_url.txt"]:
                U=open(f).read().strip(); await pg.goto(BASE+U,wait_until="domcontentloaded")
                await expect(pg.locator("main")).to_contain_text(re.compile("SP-2026|Access Denied|not available|not found",re.I))
                print(k,f,"buttons:",[x for x in await pg.locator("main").get_by_role("button").all_inner_texts() if x.strip()][:14])
        # thematic scope
        _,cv=await login(b,"cv"); cur=cv
        print("cv (other regulator, market-conduct viewer) reads reviews:",(await api(cv,"GET","/rest/v1/thematic_reviews?select=code,status"))[1][:120],"| findings:",(await api(cv,"GET","/rest/v1/thematic_review_findings?select=id"))[1][:40],"| actions:",(await api(cv,"GET","/rest/v1/thematic_review_actions?select=id"))[1][:40],"| reports:",(await api(cv,"GET","/rest/v1/thematic_review_reports?select=id"))[1][:40],"| entities:",(await api(cv,"GET","/rest/v1/thematic_review_entities?select=id"))[1][:40])
        await cv.goto(BASE+"/supervision/thematic-reviews",wait_until="domcontentloaded"); await expect(cv.locator("main")).to_contain_text(re.compile("Thematic",re.I)); print("cv list page:",(await cv.locator("main").inner_text()).replace("\n"," | ")[:400])
        await cv.goto(BASE+TR2,wait_until="domcontentloaded"); await expect(cv.locator("main")).to_contain_text(re.compile("not found|not available|Access|No ",re.I)); print("cv opens TR-2026-0002:",(await cv.locator("main").inner_text()).replace("\n"," | ")[:200])
        print("ps1 (in scope, single role) reads reviews:",(await api(ps1,"GET","/rest/v1/thematic_reviews?select=code,status"))[1][:160])
        print("ps1 adds a finding to the closed review:",(await api(ps1,"POST","/rest/v1/rpc/thematic_review_finding_save",{"_payload":{"review_id":tid,"title":"Late finding after closure","severity":"medium"}}))[1][:200])
        print("ps1 adds evidence to the closed review:",(await api(ps1,"POST","/rest/v1/thematic_review_evidence",{"review_id":tid,"evidence_type":"note","summary":"Late evidence"}))[1][:200])
    except Exception:
        await fail(cur,"o6"); raise
if __name__=="__main__": asyncio.run(run(main))
