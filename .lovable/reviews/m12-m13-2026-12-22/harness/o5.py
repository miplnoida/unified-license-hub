# T12-02 off-site review on Meridian: closing meeting, reports, finding issue, corrective action, closure gates
from ex import *
import ex
from o4 import ftab
E=ex.setexam("exam_m"); eid=E.split("/")[-1]
F=open("finding_m.txt").read().strip(); fid=F.split("/")[-1]
T1="Draft offsite review report - Meridian Commercial Bank 2025 returns"; T2="Final offsite review report - Meridian Commercial Bank 2025 returns"
async def prep(page,p,typ,title,due,summ):
    await p.get_by_role("button",name=re.compile("Prepare (another )?report")).first.click()
    if typ=="final":
        await p.locator("#rp_type").click(); await page.get_by_role("option",name="Final report").click()
    await p.locator("#rp_title").fill(title)
    if due: await p.locator("#rp_due").fill(due)
    await p.locator("#rp_sum").fill(summ); await p.locator("#rp_content").fill(summ+" Detailed observations are set out in working paper EXM-2026-00002-WP-001.")
    await p.get_by_role("button",name="Prepare report").last.click(); await tst(page,"aved|repared")
def card(p,title): return p.locator("div.rounded-md.border.p-3").filter(has_text=title)
async def life(page,label,why):
    p=await ftab(page,F,"Closure")
    await p.get_by_role("button",name=label).click()
    d=page.get_by_role("dialog"); await expect(d).to_be_visible(); await d.locator("textarea").fill(why)
    await d.get_by_role("button",name="Record decision").click(); await tst(page)
    await expect(d).to_be_hidden()
async def tryclose(page,want=None):
    p=await show(page,E,"Current step",60)
    await p.get_by_role("button",name=re.compile("Complete (examination|review|offsite)")).click(); return await tst(page,want)
async def main(b):
    cur=None
    try:
        _,ex2=await login(b,"ex2"); cur=ex2; _,is1=await login(b,"is1"); _,ps1=await login(b,"ps1")
        if "exit" in sys.argv:
            p=await show(ex2,E,"Current step",200)
            await p.get_by_role("button",name=re.compile("exit meeting",re.I)).click(); await tst(ex2)
            p=await show(ex2,E,"Current step",300)
            print("NEG report before meeting recorded"); await p.get_by_role("button",name="Prepare draft report").click(); await tst(ex2)
            p=await show(ex2,E,"Current step",60)
            await p.locator("#meeting_date").fill("2026-12-21T15:00"); await p.locator("#location").fill("Video conference with Meridian Commercial Bank")
            for i,v in [("#reg_attendees","Examiner Two"),("#reg_attendees","Examination Reviewer One"),("#ent_attendees","Chief Financial Officer")]:
                await p.locator(i).fill(v); await p.locator(i).press("Enter")
            await p.locator("#matters").fill("Declining capital adequacy trend in 2025 and the incorrect risk weight applied in the Q4 2025 return.")
            await p.locator("#initial_response").fill("Management accepts the risk-weight error and will resubmit the Q4 2025 return.")
            await p.locator("#timelines").fill("Corrected Q4 2025 return by 2027-01-31.")
            await p.get_by_role("button",name="Save",exact=True).click(); await tst(ex2,"Exit meeting record saved")
            p=await show(ex2,E,"Current step",100)
            await p.get_by_role("button",name="Prepare draft report").click(); await tst(ex2,"Moved")
        if "draft" in sys.argv:
            p=await show(ex2,E,"Current step",80)
            await prep(ex2,p,"draft",T1,"2027-01-31","The capital adequacy ratio declined in each quarter of 2025 and the Q4 ratio is overstated by an incorrect risk weight.")
            p=await show(ex2,E,"Current step",80)
            await card(p,T1).get_by_role("button",name="Send for review").click(); await tst(ex2,"aved")
            p=await show(ex2,E,"Current step",80)
            print("ex2 approves own report (expect refusal)"); await card(p,T1).get_by_role("button",name="Approve report").click(); await tst(ex2)
            cur=is1; p=await show(is1,E,"Documents & reports",80)
            await card(p,T1).get_by_role("button",name="Approve report").click(); await tst(is1,"aved")
            p=await show(is1,E,"Documents & reports",80)
            await card(p,T1).get_by_role("button",name="Issue to entity").click(); await tst(is1,"aved")
            cur=ex2; p=await show(ex2,E,"Current step",80)
            await card(p,T1).locator("textarea").fill("Management accepts the finding and will resubmit the Q4 2025 return with the correct risk weights by 31 January 2027.")
            await card(p,T1).get_by_role("button",name="Save management response").click(); await tst(ex2,"aved")
            p=await show(ex2,E,"Current step",80)
            await p.get_by_role("button",name="Record management response").click(); await tst(ex2,"Moved")
        if "fin" in sys.argv:
            print("NEG close from the wrong stage via API:",(await api(ex2,"POST","/rest/v1/rpc/examination_transition_stage",{"_examination_id":eid,"_to_stage":"closed"}))[1][:200])
            p=await show(ex2,E,"Current step",700)
            bt=p.get_by_role("button",name="Prepare final report"); print("NEG final report while the finding has no corrective action: button enabled =",await bt.is_enabled())
            print("   same via API:",(await api(ex2,"POST","/rest/v1/rpc/examination_transition_stage",{"_examination_id":eid,"_to_stage":"final_report"}))[1][:200])
            p=await ftab(ex2,F,"Closure")
            await p.locator("#finding_owner").click(); print("   officers offered:",await ex2.get_by_role("option").all_inner_texts())
            await ex2.get_by_role("option",name="Planning Supervisor One").click()
            await p.get_by_role("button",name="Assign",exact=True).click(); await tst(ex2,"Responsible officer assigned")
            await life(ex2,"Send for review","Working paper WP-001 supports the finding; ready for supervisory review.")
            cur=ps1; await life(ps1,"Issue to the entity","Reviewed against working paper WP-001; the finding is supported and is issued to the institution.")
            p=await ftab(ps1,F,"Corrective actions")
            await p.get_by_role("button",name=re.compile("corrective action",re.I)).first.click()
            d=ps1.get_by_role("dialog"); await expect(d).to_be_visible()
            await d.locator("textarea").nth(0).fill("Resubmit the Q4 2025 capital adequacy return with the correct risk weights.")
            await d.locator("textarea").nth(1).fill("The resubmitted return agrees with the prudential standard and the ratio is restated.")
            await d.locator("input").nth(0).fill("Chief Financial Officer"); await d.locator("input[type=date]").fill("2027-01-31")
            await d.get_by_role("button",name="Raise corrective action").click(); await expect(d).to_be_hidden()
            p=await ftab(ps1,F,"Corrective actions"); print("actions:",(await p.inner_text()).replace("\n"," | ")[:400])
        if "final" in sys.argv:
            cur=ex2; p=await show(ex2,E,"Current step",500)
            if await p.get_by_role("button",name="Prepare final report").count(): await p.get_by_role("button",name="Prepare final report").click(); await tst(ex2,"Moved"); p=await show(ex2,E,"Current step",300)
            print("NEG close before the final report exists via API:",(await api(ex2,"POST","/rest/v1/rpc/examination_transition_stage",{"_examination_id":eid,"_to_stage":"remediation"}))[1][:220])
            p=await show(ex2,E,"Current step",300)
            await prep(ex2,p,"final",T2,None,"Final conclusions of the offsite review of the 2025 capital adequacy returns, including the agreed corrective action.")
            p=await show(ex2,E,"Current step",80)
            await card(p,T2).get_by_role("button",name="Send for review").click(); await tst(ex2,"aved")
            p=await show(ex2,E,"Current step",80)
            cur=is1; p=await show(is1,E,"Documents & reports",80)
            await card(p,T2).get_by_role("button",name="Approve report").click(); await tst(is1,"aved")
            p=await show(is1,E,"Documents & reports",80)
            await card(p,T2).get_by_role("button",name="Issue to entity").click(); await tst(is1,"aved")
            cur=ex2; p=await show(ex2,E,"Current step",500)
        if "rem" in sys.argv:
            cur=ex2; p=await show(ex2,E,"Current step",80)
            await p.get_by_role("button",name="Start remediation").click(); await tst(ex2,"Moved")
            p=await show(ex2,E,"Current step",600)
        if "close" in sys.argv:
            cur=is1; await tryclose(is1)
            p=await show(is1,E,"Overview",1300); await is1.screenshot(path=str(SHOTS/"o5_closed.png"))
            p=await show(is1,E,"History",1500)
    except Exception:
        await fail(cur,"o5"); raise
if __name__=="__main__": asyncio.run(run(main))
