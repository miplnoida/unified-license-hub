from cfg4 import *
from peek import settle
AS=sql("select id from fp_assessments limit 1"); NM="Bank Directors Fit & Proper Panel"
async def main(b):
    if sql("select count(*) from fp_committees")=="0":
        _,p=await login(b,"admin"); m=p.locator("main"); await p.goto(BASE+"/fpa/committee"); await settle(p)
        await m.get_by_role("button",name=re.compile("New Committee")).first.click(); d=p.get_by_role("dialog"); await expect(d).to_be_visible()
        await d.get_by_role("textbox").first.fill(NM); await d.get_by_role("combobox",name="Regulator").click(); await p.get_by_role("option",name="QA-B1 Regulator").click(); await d.get_by_role("spinbutton").first.fill("2"); await d.get_by_role("button",name="Create Committee").click(); await expect(d).to_have_count(0); print(await toasts(p)); await p.wait_for_timeout(1500)
        await m.get_by_text(NM).first.click(); await p.wait_for_timeout(1500)
        for who in("Desmond Pierre","Lucille Emmanuel"):
            await m.get_by_role("button",name=re.compile("Add Member")).first.click(); d=p.get_by_role("dialog"); await expect(d).to_be_visible(); cb=d.get_by_role("combobox"); await p.wait_for_timeout(1200); await cb.first.click(); print("eligible:",await p.get_by_role("option").all_inner_texts()); await p.get_by_role("option",name=re.compile(who)).click(); await cb.nth(1).click(); o=await p.get_by_role("option").all_inner_texts(); print("roles",o); await p.get_by_role("option").first.click(); await d.get_by_role("button",name="Add Member").click(); await expect(d).to_have_count(0); await p.wait_for_timeout(1200); print(await toasts(p))
        await shot(p,"T05-04-committee")
    print(sql("select c.name,c.quorum,p.full_name,m.member_role from fp_committees c join fp_committee_members m on m.committee_id=c.id join profiles p on p.id=m.user_id"))
    _,s=await login(b,"fp-sup"); n=s.locator("main"); await s.goto(BASE+f"/fpa/assessments/{AS}"); await settle(s); await n.get_by_role("tab",name="Committee",exact=True).click(); await s.wait_for_timeout(1500); await ctl(s)
    cb=n.get_by_role("combobox").first; await cb.click(); await s.get_by_role("option",name=re.compile("Bank Directors")).click(); await n.get_by_role("button",name=re.compile("^Assign")).first.click(); await s.wait_for_timeout(2000); print("assign:",await toasts(s))
    await n.get_by_role("tab",name="Current step",exact=True).click(); await s.wait_for_timeout(1000); await n.get_by_role("button",name=re.compile("Refer to committee")).click(); await s.wait_for_timeout(2500); print("refer:",await toasts(s)); print(sql("select status from fp_assessments"))
run(main)
