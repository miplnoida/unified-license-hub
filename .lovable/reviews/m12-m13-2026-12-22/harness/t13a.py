# Connected journey on the Coral Harbour targeted examination: open from plan, team, scope, independent approval
from ex import *
import ex
from t1201b import U,PID
from t1303 import add_member
async def main(b):
    cur=None
    try:
        _,ps1=await login(b,"ps1"); cur=ps1
        if "open" in sys.argv:
            name="Coral Harbour Bank Limited"
            await ps1.goto(BASE+U,wait_until="domcontentloaded"); await expect(ps1.get_by_test_id("plan-activities")).to_be_visible()
            await ps1.get_by_role("button",name=f"Open examination for {name}").click(); d=ps1.get_by_role("dialog"); await expect(d).to_be_visible()
            await d.get_by_role("button",name="Confirm").click(); await tst(ps1,"lead examiner")
            await d.get_by_role("combobox",name="Lead examiner").click(); await ps1.get_by_role("option",name="Lead Examiner One",exact=True).click()
            await d.locator("#ex-ps").fill("2026-01-01"); await d.locator("#ex-pe").fill("2026-12-31"); await d.locator("#ex-fs").fill("2027-06-01"); await d.locator("#ex-fe").fill("2027-06-19")
            await d.get_by_role("button",name="Confirm").click()
            await expect(ps1).to_have_url(re.compile(r"/supervision/examinations/[0-9a-f-]{36}"),timeout=30000)
            open('/tmp/browser/m1213/exam_c.txt','w').write(ps1.url.replace(BASE,"")); print("EXAM:",ps1.url)
        E=ex.setexam("exam_c"); eid=E.split("/")[-1]
        _,ex1=await login(b,"ex1"); cur=ex1
        if "team" in sys.argv:
            p=await show(ex1,E,"Team",200)
            print("add out-of-scope examiner (expect refusal)"); await add_member(ex1,p,"Out of Scope Examiner","Examiner")
            p=await show(ex1,E,"Team",100)
            print("add reviewer with conflict (expect refusal)"); await add_member(ex1,p,"Examination Reviewer One","Reviewer",None,"Former employee of the institution until 2024.")
            p=await show(ex1,E,"Team",100)
            print("add reviewer"); await add_member(ex1,p,"Examination Reviewer One","Reviewer","5")
            p=await show(ex1,E,"Team",100)
            print("add examiner with declared conflict"); await add_member(ex1,p,"Examiner Two","Examiner","10","Close relative works in the institution's treasury department.")
            p=await show(ex1,E,"Team",900)
            p=await show(ex1,E,"Current step",100); await p.get_by_role("button",name="Start scoping").click(); await tst(ex1,"Scoping")
        if "scope" in sys.argv:
            p=await show(ex1,E,"Current step",100)
            await p.locator("#objectives").fill("Assess asset quality and credit risk management following the 3 - Fair published rating.")
            await p.locator("#legal_basis").fill("Banking Act, section 24 (on-site examination powers)")
            await p.locator("#risk_areas").fill("Credit risk"); await p.locator("#risk_areas").press("Enter")
            await p.locator("#risk_areas").fill("Asset quality"); await p.locator("#risk_areas").press("Enter")
            await p.locator("#exclusions").fill("Market conduct and AML/CFT are outside this examination.")
            await p.locator("#methodology").fill("Loan file sampling, provisioning review and interviews with the credit committee.")
            await p.locator("#budget_days").fill("12")
            await p.get_by_role("button",name="Save",exact=True).click(); await tst(ex1,"saved")
            print("ex1 approves own scope (expect refusal)"); await p.get_by_role("button",name="Approve scope").click(); await tst(ex1,"did not prepare")
            _,ps3=await login(b,"ps3"); cur=ps3
            sid=json.loads((await api(ex1,"GET",f"/rest/v1/examination_scoping?select=id&examination_id=eq.{eid}"))[1])[0]["id"]
            print("ps3 (other institutions only) approve via API:",(await api(ps3,"PATCH",f"/rest/v1/examination_scoping?id=eq.{sid}",{"approved_at":"2026-12-22T09:00:00Z"}))[:2])
            print("ps3 insert exit meeting via API:",(await api(ps3,"POST","/rest/v1/examination_exit_meetings",{"examination_id":eid,"matters_discussed":"Out of scope attempt to record."}))[1][:160])
            _,is1=await login(b,"is1"); cur=is1
            p=await show(is1,E,"Current step",100)
            print("is1 approves scope"); await p.get_by_role("button",name="Approve scope").click(); await tst(is1,"saved")
            p=await show(is1,E,"Current step",200)
            cur=ex1; p=await show(ex1,E,"Current step",200)
            print("ex1 edits approved scope (expect refusal)"); await p.locator("#objectives").fill("Changed after approval."); await p.get_by_role("button",name="Save",exact=True).click(); await tst(ex1,"cannot be changed")
            p=await show(ex1,E,"Current step",100)
            await p.get_by_role("button",name="Finish scoping and continue").click(); await tst(ex1,"Moved")
            p=await show(ex1,E,"Current step",1500)
            p=await show(ex1,E,"History",1200)
    except Exception:
        await fail(cur,"t13a"); raise
asyncio.run(run(main))
