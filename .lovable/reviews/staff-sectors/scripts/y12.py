from cfg4 import *
from peek import settle
import api
AS=sql("select id from fp_assessments order by created_at desc limit 1")
async def openc(p):
    m=p.locator("main"); await p.goto(BASE+"/fpa/committee"); await settle(p); await m.get_by_text("Bank Directors Fit & Proper Panel").first.click(); await p.wait_for_timeout(1500); await m.get_by_role("combobox",name="Select Assessment").click(); o=p.get_by_role("option"); print("cases offered:",await o.all_inner_texts()); await o.first.click(); await p.wait_for_timeout(1500); return m
async def main(b):
    for w in("comm","comm2"):
        if sql(f"select count(*) from fp_committee_votes v join fp_committee_members m on m.id=v.member_id join profiles p on p.id=m.user_id where v.assessment_id='{AS}' and p.email='{E[w]}'")=="1": continue
        _,p=await login(b,w); m=await openc(p); cb=m.get_by_role("combobox").filter(has_text="Choose vote"); go=m.get_by_role("button",name="Record Vote",exact=True); print("vote button without a choice:",await go.is_enabled())
        if w=="comm": await cb.click(); await p.get_by_role("option",name=re.compile("Reject")).click(); await go.click(); await p.wait_for_timeout(1500); print("reject without a reason:",await toasts(p)); await shot(p,"T05-04-B-reject-no-reason"); cb=m.get_by_role("combobox").filter(has_text="Reject")
        await cb.click(); await p.get_by_role("option",name=re.compile("^Approve(?! with)")).click(); await m.get_by_placeholder(re.compile("rationale for this vote|Justification is required")).fill("Qualifications, experience and searches reviewed; meets the criteria."); await go.click(); await p.wait_for_timeout(2500); print(w,"voted:",await toasts(p)); await shot(p,"T05-04-vote-"+w)
        if w=="comm": print("decision with 1 of 2 votes:",[ (x,api.rpc(x,"fp_record_committee_decision",{"_assessment_id":AS})[1]['message'][:90]) for x in("fp-sup","admin")])
        print("second vote by the same member:",api.rpc(w,"fp_committee_cast_vote",{"_assessment_id":AS,"_vote":"reject","_justification":"Changing my earlier vote"})[1]['message'])
    for x in("fp-other","fp-sup-other","comm","A"): r=api.rpc(x,"fp_record_committee_decision",{"_assessment_id":AS}); print("decision by",x,r[0],str(r[1])[:200])
    for x in("fp-sup-other","fp","comm"): r=api.rpc(x,"fp_determination_record",{"_assessment_id":AS,"_individual_id":sql("select id from fp_individuals limit 1"),"_outcome":"approved","_rationale":"Attempt for the refusal check"}); print("determination by",x,r[0],str(r[1])[:200])
    _,s=await login(b,"fp-sup"); n=await openc(s); await n.get_by_test_id("fp-record-decision").click(); await s.wait_for_timeout(2500); print("decision:",await toasts(s)); await shot(s,"T05-04-decision"); print(sql(f"select outcome,quorum_met,tally->>'votes' from fp_committee_decision_snapshots where assessment_id='{AS}'"))
    await s.goto(BASE+f"/fpa/assessments/{AS}"); await settle(s); await n.get_by_role("tab",name="Determination",exact=True).click(); await s.wait_for_timeout(1200); await ctl(s); print((await n.inner_text()).replace("\n"," | ")[700:1600])
run(main)
