from ex import *
E=open("exam_m.txt").read().strip().split("?")[0]; eid=E.split("/")[-1]; EC=open("exam_c.txt").read().strip().split("?")[0]; ecid=EC.split("/")[-1]
F=open("finding_m.txt").read().strip(); fid=F.split("/")[-1]
TR2=open("thematic_url_tr2.txt").read().strip(); tid2=TR2.split("/")[-1]; TR3=open("thematic_url.txt").read().strip(); tid3=TR3.split("/")[-1]
OLD="3991cc6d-9780-477d-a430-740312e8d913"
async def main(b):
    _,ps1=await login(b,"ps1"); _,cv=await login(b,"cv"); _,oos=await login(b,"oos"); _,inst2=await login(b,"inst2"); _,inst3=await login(b,"inst3"); _,is1=await login(b,"is1"); _,pa2=await login(b,"pa2")
    print("ps1 roles check - reads reviews:",(await api(ps1,"GET","/rest/v1/thematic_reviews?select=code,status&order=code"))[1][:200])
    print("ps1 adds other-regulator institution to TR3:",(await api(ps1,"POST","/rest/v1/thematic_review_entities",{"review_id":tid3,"licensee_id":OLD}))[1][:220])
    print("cv reads TR3:",(await api(cv,"GET",f"/rest/v1/thematic_reviews?select=code&id=eq.{tid3}"))[1][:60],"| cv sets status:",(await api(cv,"POST","/rest/v1/rpc/thematic_review_set_status",{"_review_id":tid3,"_status":"analysis"}))[1][:120],"| cv adds evidence:",(await api(cv,"POST","/rest/v1/thematic_review_evidence",{"review_id":tid3,"source_type":"document","notes":"Out of scope"}))[1][:140])
    await cv.goto(BASE+TR3,wait_until="domcontentloaded"); await expect(cv.get_by_test_id("thematic-review-unavailable")).to_be_visible(); print("cv opens TR3 page:",(await cv.get_by_test_id("thematic-review-unavailable").inner_text()).replace("\n"," | "))
    print("ps1 adds finding to closed TR2:",(await api(ps1,"POST","/rest/v1/rpc/thematic_review_finding_save",{"_payload":{"review_id":tid2,"title":"Late finding after closure","severity":"medium"}}))[1][:200])
    print("ps1 adds evidence to closed TR2:",(await api(ps1,"POST","/rest/v1/thematic_review_evidence",{"review_id":tid2,"source_type":"document","notes":"Late evidence"}))[1][:200])
    for k,pg in [("oos",oos),("pa2",pa2),("is1",is1),("ps1",ps1),("inst3",inst3)]:
        print(k,"reads Meridian finding:",(await api(pg,"GET",f"/rest/v1/supervisory_finding?select=reference&id=eq.{fid}"))[1][:60],"| its action:",(await api(pg,"GET",f"/rest/v1/supervisory_remediation_action?select=reference&finding_id=eq.{fid}"))[1][:60])
    print("inst2 Coral issued reports:",(await api(inst2,"GET",f"/rest/v1/examination_reports?select=report_type,status&examination_id=eq.{ecid}"))[1][:200])
    print("inst3 Meridian issued reports:",(await api(inst3,"GET",f"/rest/v1/examination_reports?select=report_type,status&examination_id=eq.{eid}"))[1][:200])
    await inst3.goto(BASE+"/entity/examination-requests",wait_until="domcontentloaded"); await expect(inst3.locator("main")).to_contain_text("Answered (1)"); print("inst3 requests page after closure:",(await inst3.locator("main").inner_text()).replace("\n"," | ")[150:650])
asyncio.run(run(main))
