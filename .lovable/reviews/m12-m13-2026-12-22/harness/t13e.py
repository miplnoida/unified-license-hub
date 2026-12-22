from ex import *
import ex
E=ex.setexam("exam_c"); eid=E.split("/")[-1]
async def main(b):
    cur=None
    try:
        _,ex1=await login(b,"ex1"); cur=ex1
        p=await show(ex1,E,"Current step",100)
        print("NEG draft report before exit meeting recorded"); await p.get_by_role("button",name="Prepare draft report").click(); await tst(ex1,"took place|exit meeting")
        p=await show(ex1,E,"Current step",60); print("stage after refusal:",await stage(ex1))
        print("NEG save empty"); await p.get_by_role("button",name="Save",exact=True).click(); await tst(ex1,"took place")
        await p.locator("#meeting_date").fill("2027-02-01T10:00"); await p.locator("#location").fill("Coral Harbour Bank head office, Basseterre")
        for i,v in [("#reg_attendees","Examiner One"),("#reg_attendees","Supervisor One"),("#ent_attendees","Chief Executive Officer"),("#ent_attendees","Chief Credit Officer")]:
            await p.locator(i).fill(v); await p.locator(i).press("Enter")
        await p.locator("#matters").fill("Loan classification exceptions, understated provisions and the timetable for the draft report.")
        print("NEG future meeting date"); await p.get_by_role("button",name="Save",exact=True).click(); await tst(ex1,"future")
        await p.locator("#meeting_date").fill("2026-12-21T14:00"); await p.locator("#matters").fill("short")
        print("NEG matters too short"); await p.get_by_role("button",name="Save",exact=True).click(); await tst(ex1,"10 characters|matters")
        await p.locator("#matters").fill("Loan classification exceptions, understated provisions and the timetable for the draft report.")
        await p.locator("#initial_response").fill("Management accepts three of the four exceptions and disputes the classification of one loan pending a new valuation.")
        await p.locator("#timelines").fill("Reclassification by 2027-01-31; additional provisions booked by 2027-03-31.")
        await p.get_by_role("button",name="Save",exact=True).click(); await tst(ex1,"Exit meeting record saved")
        p=await show(ex1,E,"Exit meeting",900)
        for i in ["#meeting_date","#location","#matters","#initial_response","#timelines"]: print("  reload",i,"=",await p.locator(i).input_value())
        _,is1=await login(b,"is1"); cur=is1; p=await show(is1,E,"Exit meeting",500); print("  is1 sees matters:",await p.locator("#matters").input_value())
        for k in ["oos","inst2","ps3"]:
            _,pg=await login(b,k)
            print(k,"reads exit meeting:",(await api(pg,"GET",f"/rest/v1/examination_exit_meetings?select=id&examination_id=eq.{eid}"))[1][:60],"| writes:",(await api(pg,"PATCH",f"/rest/v1/examination_exit_meetings?examination_id=eq.{eid}",{"matters_discussed":"Changed by a user outside the examination."}))[:2])
            await pg.context.close()
        cur=ex1; p=await show(ex1,E,"Exit meeting",50); print("  after outsiders, matters:",await p.locator("#matters").input_value())
        p=await show(ex1,E,"History",500)
        p=await show(ex1,E,"Current step",100)
        await p.get_by_role("button",name="Prepare draft report").click(); await tst(ex1,"Moved")
        p=await show(ex1,E,"Current step",1500)
    except Exception:
        await fail(cur,"t13e"); raise
asyncio.run(run(main))
