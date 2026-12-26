import api
from r13 import *
async def main(b):
    a=sys.argv
    if "neg" in a:
        v1=sql("select v.id from return_filing_versions v join return_filings f on f.id=v.return_filing_id where f.filing_reference like 'FIL-2026-000001%'")
        q("correction without a reason","ret-sup","returns_review_filing",{"_version_id":v1,"_action":"REQUEST_CORRECTION","_reason":""}); q("decide while a correction is outstanding","ret-sup","returns_review_filing",{"_version_id":V(),"_action":"APPROVE_STEP","_reason":"Attempt for the refusal check"})
        q("another institution answers the request","m-institution-a","returns_respond_to_request",{"_request_id":sql(f"select id from return_filing_requests where return_filing_id='{FID}' limit 1"),"_response":"Attempt for the refusal check"})
    if "answer" in a:
        _,p=await login(b,"m-institution-c"); await op(p,F); m=p.locator("main")
        t=m.get_by_placeholder(re.compile("Respond to this request"))
        if await t.count(): await t.first.fill("Notes and coins restated from the ledger extract."); await m.get_by_role("button",name="Submit response").first.click(); await p.wait_for_timeout(2500); print("answer:",await toasts(p)); await op(p,F)
        await m.get_by_role("button",name=re.compile("^1. ")).click(); await settle(p)
        if "bal" in a: await m.get_by_role("button",name=re.compile("CAPITAL ACCOUNTS")).click(); await p.wait_for_timeout(800)
        for k in range(5):
            i=m.locator("input:not([disabled]):not([type=checkbox]):not([type=file]):not([type=radio])").filter(visible=True)
            if await i.count(): await i.first.fill("1250"); print("changed on section",k+1); await m.get_by_role("button",name="Save draft").click(); await p.wait_for_timeout(1500); break
            await m.get_by_role("button",name="Next",exact=True).click(); await p.wait_for_timeout(700)
        for f in("1. ","2. "):
            await m.get_by_role("button",name=re.compile("^"+re.escape(f))).click(); await settle(p); await m.get_by_role("button",name="Mark form complete").click(); await p.wait_for_timeout(2500); print(await toasts(p))
        await op(p,F); await m.get_by_role("button",name="Validate",exact=True).click(); await p.wait_for_timeout(2500); print(await toasts(p))
        await m.get_by_role("button",name="Review & submit").first.click(); cb=m.get_by_role("checkbox").last; await expect(cb).to_be_visible(); await cb.check(); s=m.get_by_role("button",name=re.compile("^Submit return|^Resubmit")).last; await expect(s).to_be_enabled(); await s.click(); await p.wait_for_timeout(4000); await op(p,F); print((await m.inner_text()).replace("\n"," | ")[150:450]); await shot(p,"T09-04-B-resubmitted")
    for w,l in(("ret-sup","l1"),("admin","l2")):
        if l not in a: continue
        _,s=await login(b,w); m=s.locator("main"); await op(s,R); print(w,"offered:",await acts(s)); await m.get_by_role("button",name=re.compile("^Approve Level")).first.click(); d=s.get_by_role("dialog").or_(s.get_by_role("alertdialog")); await s.wait_for_timeout(800); c=d if await d.count() else m
        if await c.get_by_role("textbox").count(): await c.get_by_role("textbox").last.fill("Restated figures agree with the ledger extract.")
        await c.get_by_role("button",name=re.compile("Confirm|Approve|Record")).last.click(); await s.wait_for_timeout(3500); print(await toasts(s)); await op(s,R); print((await m.inner_text()).replace("\n"," | ")[150:620]); await shot(s,"T09-04-B-"+l)
    if "after" in a:
        v=V(); q("change accepted answers","m-institution-c","returns_attach_form_response",{"_requirement_id":sql(f"select id from return_filing_form_requirements where return_filing_version_id='{v}' limit 1"),"_form_response_id":sql(f"select form_response_id from return_filing_form_requirements where return_filing_version_id='{v}' limit 1"),"_completion":"COMPLETED"})
        rid=sql(f"select form_response_id from return_filing_form_requirements where return_filing_version_id='{v}' limit 1"); print("direct answer change:",rest("m-institution-c","PATCH",f"/rest/v1/form_responses?id=eq.{rid}",{"response_data":{}},"return=representation"))
        q("ask for a correction after acceptance","ret-sup","returns_review_filing",{"_version_id":v,"_action":"REQUEST_CORRECTION","_reason":"Attempt for the refusal check"})
run(main)
