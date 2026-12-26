"""T09-04-B: correction and comments. Institution answers, first level asks for a correction, institution resubmits, two levels approve."""
import api
from r10 import *
async def op(p,url):
    await p.goto(BASE+url); await settle(p)
async def acts(p): return [x for x in await p.locator("main").get_by_role("button").all_inner_texts() if re.search("Approve|Reject|correction|Escalate|Send back|information|Validate|validation|RFI",x)]
R=F.replace("/entity","")
async def main(b):
    _,o=await login(b,"ret-1"); await op(o,R); print("level 1 offered:",await acts(o))
    N=lambda: sql(f"select md5((select string_agg(f::text,'') from return_filings f)||(select string_agg(w::text,'' order by id) from return_filing_versions w)||(select coalesce(string_agg(r::text,'' order by id),'') from return_filing_requests r)||(select string_agg(w.status||w.current_step_key,'' order by id) from workflow_instances w where entity_type='return_filing'))")
    s0=N(); v=V()
    for w in("ret-other","m-institution-c","m-institution-a","h.marquis@qa.olras.invalid","m-readonly","A","ret",None):
        q("ask for a correction",w,"returns_review_filing",{"_version_id":v,"_action":"REQUEST_CORRECTION","_reason":"Attempt for the refusal check"})
        q("approve level 1",w,"returns_review_filing",{"_version_id":v,"_action":"APPROVE_STEP","_reason":"Attempt for the refusal check"})
        q("raise a question",w,"returns_raise_rfi",{"_version_id":v,"_message":"Attempt for the refusal check"}) if w!="ret" else None
    q("correction without a reason","ret-1","returns_review_filing",{"_version_id":v,"_action":"REQUEST_CORRECTION","_reason":""})
    q("accept, skipping the levels","ret-1","returns_review_filing",{"_version_id":v,"_action":"ACCEPT","_reason":"Attempt for the refusal check"})
    q("change answers while under review","m-institution-c","returns_attach_form_response",{"_requirement_id":sql(f"select id from return_filing_form_requirements where return_filing_version_id='{v}' limit 1"),"_form_response_id":sql(f"select form_response_id from return_filing_form_requirements where return_filing_version_id='{v}' limit 1"),"_completion":"COMPLETED"})
    q("start a second version while under review","m-institution-c","returns_open_filing",{"_period_id":sql(f"select reporting_period_id from return_filings where id='{FID}'")}) if "x" in sys.argv else None
    print("NOTHING CHANGED",s0==N())
if __name__=="__main__": run(main)
