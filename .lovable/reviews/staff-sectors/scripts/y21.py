from cfg4 import *
from peek import settle
import api
A=sql("select id from prudential_assessments where id::text not like '00000000%' order by created_at desc limit 1"); G='00000000-0000-4000-8000-0000000014b2'
H=lambda: sql("select md5(string_agg(a::text,'' order by id)) from prudential_assessments a")
def q(l,w,fn,a):
    h=H(); s,r=api.rpc(w,fn,a); m=(r.get('message') or str(r)) if isinstance(r,dict) else str(r); print(f"{l:42} {str(w):16} {s} changed={h!=H()} {m[:130]}",flush=True)
T=lambda to,r="Attempt for the refusal check": {"_assessment_id":A,"_to_status":to,"_reason":r}
async def main(b):
    P=("A","m-readonly","fin","m-outofscope","m-conduct","m-institution-b","ret-sup",None)
    q("submit without a rationale","m-examiner","prudential_assessment_transition",T("submitted"))
    for w in P: q("create for this institution",w,"prudential_assessment_create",{"_entity_id":G,"_period_start":"2027-01-01","_period_end":"2027-06-30"}); q("change the draft",w,"prudential_assessment_save_draft",{"_assessment_id":A,"_patch":{"rationale":"Attempt for the refusal check"}}); q("submit it",w,"prudential_assessment_transition",T("submitted"))
    q("period ends before it starts","m-examiner","prudential_assessment_create",{"_entity_id":G,"_period_start":"2027-06-30","_period_end":"2027-01-01"}); q("draft period turned around","m-examiner","prudential_assessment_save_draft",{"_assessment_id":A,"_patch":{"period_end":"2026-01-01"}}); q("rating the screen never offers","m-examiner","prudential_assessment_save_draft",{"_assessment_id":A,"_patch":{"overall_rating":"9 - Perfect"}}); q("institution of another regulator","m-examiner","prudential_assessment_create",{"_entity_id":'00000000-0000-4000-8000-0000000014b3',"_period_start":"2027-01-01","_period_end":"2027-06-30"})
    q("status set through the draft save","m-examiner","prudential_assessment_save_draft",{"_assessment_id":A,"_patch":{"status":"approved","approved_by":uid(1401)}}); print("direct write:",api.rest("m-examiner","PATCH",f"/rest/v1/prudential_assessments?id=eq.{A}",{"status":"approved"},"return=representation")); q("approve a draft","m-supervisor","prudential_assessment_transition",T("approved"))
    _,p=await login(b,"m-examiner"); m=p.locator("main"); await p.goto(BASE+f"/prudential/assessments/{A}"); await settle(p); await m.get_by_role("tab",name="Risk assessment").click(); await settle(p)
    if sql(f"select status from prudential_assessments where id='{A}'")=="draft":
        await m.get_by_role("combobox",name="Overall rating").click(); await p.get_by_role("option",name=re.compile("^2")).click(); I=m.get_by_role("textbox"); await I.nth(0).fill("Capital and liquidity stayed above the minimum in the first half of 2027."); await I.nth(1).fill("Condition stable."); await I.nth(2).fill("Continue quarterly monitoring."); await m.get_by_role("button",name="Save assessment").click(); await p.wait_for_timeout(2500); print(await toasts(p)); await m.get_by_role("tab",name="Current step").click(); await settle(p); await m.get_by_role("button",name="Submit for review").click(); await p.wait_for_timeout(2500); print("submit:",await toasts(p),sql(f"select status from prudential_assessments where id='{A}'")); await shot(p,"T10-02-B-submitted")
    q("author reviews own","m-examiner","prudential_assessment_transition",T("reviewed")); q("approve before review","m-supervisor2","prudential_assessment_transition",T("approved")); q("submit twice","m-examiner","prudential_assessment_transition",T("submitted")); q("change after submission","m-examiner","prudential_assessment_save_draft",{"_assessment_id":A,"_patch":{"rationale":"Changed after submission"}})
    for w in P: q("review it",w,"prudential_assessment_transition",T("reviewed"))
    q("return without a reason","m-supervisor","prudential_assessment_transition",T("returned_for_revision",None))
    _,s=await login(b,"m-supervisor"); n=s.locator("main"); await s.goto(BASE+f"/prudential/assessments/{A}"); await settle(s); await ctl(s)
run(main)
