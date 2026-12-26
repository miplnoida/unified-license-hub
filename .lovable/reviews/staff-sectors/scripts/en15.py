from e13 import *
C="00000000-0000-4000-8000-0000000014e3"
def go():
    st=lambda: sql(f"select md5(e::text) from enforcement_actions e where id='{C}'"); S=st()
    def q(l,w,fn,a): r=rpc(w,fn,a); m=(r[1].get('message') or r[1].get('error') or str(r[1])) if isinstance(r[1],dict) else str(r[1]); print(f"{l:42} {str(w):16} {r[0]} {m[:150]}")
    D=lambda **k:{"_case_id":C,"_action":"MAKE_DECISION","_payload":{"decision_outcome":"penalty","legal_basis":"Act","rationale":"Decision attempted for the refusal check",**k}}
    for w in("m-supervisor2",): q("decision by the officer who referred it",w,"enforcement_case_action",D())
    for w in("m-enforcement","m-outofscope","other","m-readonly","ro","A","fin","m-examiner","m-appeals","m-institution-a","m-institution-b","h.marquis@qa.olras.invalid",None): q("decision",w,"enforcement_case_action",D())
    q("no reason","m-decision","enforcement_case_action",{"_case_id":C,"_action":"MAKE_DECISION","_payload":{"decision_outcome":"penalty"}}); q("no outcome","m-decision","enforcement_case_action",{"_case_id":C,"_action":"MAKE_DECISION","_payload":{"rationale":"Decision attempted for the refusal check"}})
    q("sanction before a decision","m-decision","enforcement_case_action",{"_case_id":C,"_action":"IMPOSE_SANCTION","_payload":{"penalty_amount":10,"rationale":"Attempt before a decision exists"}}); q("unknown action","m-decision","enforcement_case_action",{"_case_id":C,"_action":"X","_payload":{}})
    for w,l in(("m-institution-b","representation by another institution"),("m-institution-a","representation after the deadline"),("m-readonly","representation by staff"),(None,"representation signed out")): q(l,w,"enforcement_institution_submit",{"_case_id":C,"_kind":"representation","_payload":{"text":"Representation submitted for the refusal check."}})
    q("empty representation","m-institution-a","enforcement_institution_submit",{"_case_id":C,"_kind":"representation","_payload":{"text":""}})
    print("direct write",[(w,rest(w,"PATCH",f"/rest/v1/enforcement_actions?id=eq.{C}",{"severity":"low"},"return=representation")[:2]) for w in("m-outofscope","other","m-readonly","m-institution-a","m-enforcement")]); print("NOTHING CHANGED",S==st())
async def main(b):
    go()
    if "decide" in sys.argv:
        _,p=await login(b,"m-decision"); await p.goto(BASE+"/enforcement/"+C); await settle(p); await p.get_by_role("button",name="Make enforcement decision").first.click(); d=p.get_by_role("dialog"); await expect(d).to_be_visible()
        print("Confirm enabled empty:",await d.get_by_role("button",name="Confirm").is_enabled()); await d.get_by_role("combobox").first.click(); print("outcomes",await p.get_by_role("option").all_inner_texts()); await p.get_by_role("option").nth(1).click(); await d.get_by_role("textbox").nth(0).fill("Financial Services Regulatory Act, section 40"); await d.get_by_role("textbox").nth(1).fill("The published schedule stayed incorrect after the remediation date."); await shot(p,"T15-06-B-decision"); await d.get_by_role("button",name="Confirm").click(); await p.wait_for_timeout(1500); print(await toasts(p)); await p.reload(); await settle(p); print((await p.locator("main").inner_text()).replace("\n"," | ")[:500]); await shot(p,"T15-06-B-decided")
run(main)
