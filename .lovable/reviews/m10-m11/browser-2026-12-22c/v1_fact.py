from v_lib import *
P={"fact_code":"CROSS_BORDER_TRANSFER_SHARE","value":"8","numerator":"80","denominator":"1000","as_of_date":"2027-12-31"}
def neg():
    f=lambda who,extra: rpc(who,"supervisory_assessment_fact_set",{"_assessment_id":A,"_payload":{**P,**extra}})
    show("manual source (not in approved settings)",f("amloff",{"source_type":"MANUAL","note":"Officer estimate entered by hand."}))
    show("no source reference",f("amloff",{"source_type":"RETURN"}))
    show("reference not the approved one",f("amloff",{"source_type":"RETURN","source_reference":"Management letter 2027"}))
    show("no source version",f("amloff",{"source_type":"RETURN","source_reference":REF}))
    show("no evidence",f("amloff",{"source_type":"RETURN","source_reference":REF,"source_version":"2027-Q4 v1"}))
    show("unknown evidence",f("amloff",{"source_type":"RETURN","source_reference":REF,"source_version":"2027-Q4 v1","evidence_id":"11111111-1111-4111-8111-111111111111"}))
    show("read-only officer",f("ro",{"source_type":"RETURN","source_reference":REF,"source_version":"v1"}))
    show("other officer (not case owner)",f("amlsen",{"source_type":"RETURN","source_reference":REF,"source_version":"v1"}))
    show("signed out",f(None,{"source_type":"RETURN","source_reference":REF,"source_version":"v1"}))
    q=lambda obj: rpc("amloff","supervisory_assessment_evidence_link",{"_assessment_id":A,"_payload":{"evidence_type":"REGULATORY_RETURN","source_object_id":obj,"methodology_dimension_id":DIM}})
    show("another institution's return as evidence",q(OTHER))
import subprocess
DIM=subprocess.run(["psql","-Atc","select id from supervisory_methodology_dimension where methodology_id='34df6c54-49c8-4cfa-b4e4-91eb6fe73eb3' and dimension_code='AML_TECH_CERT_INHERENT_C'"],capture_output=True,text=True).stdout.strip()
async def main(b):
    neg()
    ctx,page=await login(b,"amloff")
    try:
        tp=await open_wf(page,A)
        lab="AML_TECH_CERT_INHERENT_C"
        await tp.get_by_role("button",name=re.compile(lab+r" weight")).click()
        rg=tp.get_by_role("region",name=re.compile(lab+r" weight"))
        await rg.get_by_role("button",name="Link evidence").first.click()
        d=page.get_by_role("dialog"); await expect(d).to_be_visible()
        await d.get_by_role("combobox").first.click(); await page.get_by_role("option",name="Regulatory return").click()
        for obj,label in ((OTHER,"other institution"),(FILING,"own institution")):
            await d.locator("#evidence-source-id").fill(obj)
            async with page.expect_response(lambda r: "supervisory_assessment_evidence_link" in r.url) as ri:
                await d.get_by_role("button",name="Link evidence").click()
            r=await ri.value; print("screen evidence link",label,r.status,(await r.text())[:200])
            if r.status>=400: print("  shown:",(await d.get_by_role("alert").inner_text())[:160])
        await expect(d).to_be_hidden(timeout=20000)
        await tp.get_by_role("button",name=re.compile(lab+r" weight")).click()
        await rec(page,tp,"8","80","1000","","2027-Q4 version 1",True)
        await rec(page,tp,"8","80","1000",REF,"2027-Q4 version 1",False)
        s=await rec(page,tp,"8","80","1000",REF+", 2027-Q4","2027-Q4 version 1",True); assert s<400
        await page.reload(wait_until="domcontentloaded"); tp=await open_wf(page,A)
        print("FACTS after reload:"," ".join(l.strip() for l in (await sect(tp)).split("\n") if "text:" in l or "paragraph" in l)[:900])
        print("READY:",await ready(page))
        await page.screenshot(path=str(SHOTS/"v1_fact.png"))
    except Exception: await fail(page,"v1"); raise
asyncio.run(run(main))
