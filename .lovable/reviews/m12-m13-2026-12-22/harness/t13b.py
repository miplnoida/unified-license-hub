from ex import *
import ex
E=ex.setexam("exam_c"); eid=E.split("/")[-1]
async def addreq(page,p,title,frm,fmt,due,desc):
    await p.get_by_role("button",name="Add request").first.click()
    await p.locator("#dr_title").fill(title); await p.locator("#dr_from").fill(frm); await p.locator("#dr_format").fill(fmt)
    if due: await p.locator("#dr_due").fill(due)
    if desc: await p.locator("#dr_desc").fill(desc)
    await p.get_by_role("button",name="Add request").last.click(); await tst(page,"saved")
async def reqs(page,who):
    await page.goto(BASE+"/entity/examination-requests",wait_until="domcontentloaded")
    await expect(page.locator("main")).to_contain_text(re.compile(r"To answer \(\d+\)|Access Denied|not available|could not be loaded"))
    print(f"--- {who} Examination Requests:",(await page.locator("main").inner_text()).replace("\n"," | ")[:1300])
async def main(b):
    cur=None
    try:
        _,ex1=await login(b,"ex1"); cur=ex1
        if "issue" in sys.argv:
            p=await show(ex1,E,"Current step",100)
            print("   delete the incomplete draft"); await p.get_by_role("button",name="Remove request").first.click(); await tst(ex1,"Removed")
            p=await show(ex1,E,"Current step",100)
            await addreq(ex1,p,"Loan portfolio listing at 30 November 2026","Chief Credit Officer","Excel or PDF","2027-01-15","Full loan listing with classification, days past due, collateral value and provisions held.")
            p=await show(ex1,E,"Current step",100)
            await addreq(ex1,p,"Credit committee minutes for 2026","Company Secretary","PDF","2027-01-20","Signed minutes of every credit committee meeting held in 2026.")
            p=await show(ex1,E,"Current step",100)
            await p.locator("div.rounded-md.border.p-3").filter(has_text="Loan portfolio listing at 30 November 2026").get_by_role("button",name="Send request").click(); await tst(ex1,"issued")
            p=await show(ex1,E,"Current step",900)
        _,inst2=await login(b,"inst2"); _,inst1=await login(b,"inst1")
        if "respond" in sys.argv:
            cur=inst1; await reqs(inst1,"inst1 (Windward)")
            rid=json.loads((await api(ex1,"GET",f"/rest/v1/examination_data_requests?select=id,reference,status&examination_id=eq.{eid}&order=item_no"))[1]); print("requests:",rid)
            issued=[r for r in rid if r["status"]!="draft"][0]["id"]; draft=[r for r in rid if r["status"]=="draft"][0]["id"]
            print("inst1 answers Coral's request via API:",await api(inst1,"POST","/rest/v1/rpc/examination_data_request_respond",{"_request_id":issued,"_response":"Response from another institution.","_document_ids":[]}))
            print("inst2 answers an unsent draft via API:",await api(inst2,"POST","/rest/v1/rpc/examination_data_request_respond",{"_request_id":draft,"_response":"Response to a request not yet sent.","_document_ids":[]}))
            print("inst2 reads exam record:",(await api(inst2,"GET",f"/rest/v1/examinations?select=reference&id=eq.{eid}"))[1][:80], "| scoping:",(await api(inst2,"GET",f"/rest/v1/examination_scoping?select=id&examination_id=eq.{eid}"))[1][:80])
            cur=inst2; await reqs(inst2,"inst2 (Coral Harbour)")
            card=inst2.locator("[data-testid^='exam-request-']").first
            await card.get_by_role("button",name="Respond").click()
            await card.locator("textarea").fill("short"); await card.get_by_role("button",name="Send response").click()
            await expect(card.get_by_role("alert")).to_be_visible(); print("NEG short response:",await card.get_by_role("alert").inner_text())
            await card.locator("textarea").fill("The loan portfolio listing at 30 November 2026 is attached. Collateral values are as at the latest valuation date.")
            await card.locator("input[type=file]").set_input_files("/tmp/browser/m1213/loan-portfolio-listing-2026.pdf")
            await expect(card.get_by_text("loan-portfolio-listing-2026.pdf")).to_be_visible()
            await card.get_by_role("button",name="Send response").click(); await tst(inst2,"Response sent")
            await reqs(inst2,"inst2 after response (reloaded)")
            await inst2.screenshot(path=str(SHOTS/"t13b_inst.png"))
        if "verify" in sys.argv:
            cur=ex1; p=await show(ex1,E,"Data requests",1500)
            await p.screenshot(path=str(SHOTS/"t13b_staff.png"))
            docs=p.get_by_test_id("response-documents"); print("staff sees documents:",await docs.count(), (await docs.first.inner_text()) if await docs.count() else "")
            async with ex1.expect_popup() as pop:
                await docs.first.get_by_role("button").first.click()
            pg=await pop.value; print("document opened in new tab:",pg.url[:60]); await pg.close()
            card=p.locator("div.rounded-md.border.p-3").filter(has_text="Loan portfolio listing at 30 November 2026")
            print("card buttons:",await card.get_by_role("button").all_inner_texts())
            await card.get_by_role("button",name=re.compile("Record|response",re.I)).first.click()
            await card.locator("textarea").nth(1).fill("Provisioning policy referred to in the listing was not included.")
            await card.get_by_role("button",name="Partially received").click(); await tst(ex1,"recorded")
            cur=inst2; await reqs(inst2,"inst2 after partial")
            card=inst2.locator("[data-testid^='exam-request-']").first
            await card.get_by_role("button",name="Respond").click()
            await card.locator("textarea").fill("The provisioning policy approved by the board in 2026 is attached as requested.")
            await card.locator("input[type=file]").set_input_files("/tmp/browser/m1213/provisioning-policy-2026.pdf")
            await card.get_by_role("button",name="Send response").click(); await tst(inst2,"Response sent")
            cur=ex1; p=await show(ex1,E,"Data requests",300)
            card=p.locator("div.rounded-md.border.p-3").filter(has_text="Loan portfolio listing at 30 November 2026")
            await card.get_by_role("button",name=re.compile("Record|response",re.I)).first.click()
            await card.get_by_role("button",name="Fully received").click(); await tst(ex1,"recorded")
            p=await show(ex1,E,"Data requests",1600)
            print("delete issued request via API:",await api(ex1,"DELETE",f"/rest/v1/examination_data_requests?examination_id=eq.{eid}&status=eq.received"))
            await reqs(inst2,"inst2 final"); 
            print("inst2 answers accepted request again:",await api(inst2,"POST","/rest/v1/rpc/examination_data_request_respond",{"_request_id":json.loads((await api(ex1,"GET",f"/rest/v1/examination_data_requests?select=id&examination_id=eq.{eid}&status=eq.received"))[1])[0]["id"],"_response":"Late additional response after acceptance.","_document_ids":[]}))
            _,oos=await login(b,"oos")
            print("oos reads requests:",await api(oos,"GET",f"/rest/v1/examination_data_requests?select=reference&examination_id=eq.{eid}"))
            print("oos signs document:",await api(oos,"POST","/storage/v1/object/sign/secure-documents/35513615-a780-4d09-9a24-4f3097cb926a/form-management/examination_data_request/bd774c37-4192-4342-bcba-26af795b265e/examination_response/4b02a425-bbdc-4129-9642-a805b63138d2/v1/1797931680394-loan-portfolio-listing-2026.pdf",{"expiresIn":60}))
            print("inst1 signs document:",await api(inst1,"POST","/storage/v1/object/sign/secure-documents/35513615-a780-4d09-9a24-4f3097cb926a/form-management/examination_data_request/bd774c37-4192-4342-bcba-26af795b265e/examination_response/4b02a425-bbdc-4129-9642-a805b63138d2/v1/1797931680394-loan-portfolio-listing-2026.pdf",{"expiresIn":60}))
            _,is1=await login(b,"is1"); p=await show(is1,E,"History",1500)
    except Exception:
        await fail(cur,"t13b"); raise
if __name__=="__main__": asyncio.run(run(main))
