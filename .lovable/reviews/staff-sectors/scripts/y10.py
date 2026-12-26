from cfg4 import *
from peek import settle
OLD=sql("select id from fp_assessments order by created_at limit 1"); R="No live provider is connected. The officer searched the public sources by hand and found no match for this person."
async def main(b):
    _,p=await login(b,"fp"); m=p.locator("main")
    if sql(f"select status from fp_assessments where id='{OLD}'")=="awaiting_committee":
        IN=sql("select id from fp_individuals limit 1"); print("practice case set aside (deferred):",rpc_("fp-sup","fp_determination_record",{"_assessment_id":OLD,"_individual_id":IN,"_outcome":"deferred","_rationale":"Set aside: a committee decision was recorded before voting during a refusal check."}),rpc_("fp","fp_assessment_set_status",{"_assessment_id":OLD,"_status":"closed","_note":"Set aside and replaced"}))
    if sql("select count(*) from fp_assessments")=="1":
        await p.goto(BASE+"/fpa/initiation"); await settle(p); await m.get_by_role("button",name="Initiate").first.click(); d=p.get_by_role("dialog"); await expect(d).to_be_visible(); go=d.get_by_role("button",name=re.compile("^Initiate|^Start|^Create")).last
        await d.get_by_placeholder(re.compile("Type at least 2")).fill("Helena"); await p.wait_for_timeout(1500); await d.get_by_text("Helena Marquis").first.click()
        await d.get_by_placeholder(re.compile("Type 2\\+")).fill("000006"); await p.wait_for_timeout(1800); await d.get_by_text(re.compile("APP-2026-000006")).first.click()
        await d.get_by_placeholder(re.compile("Reason or ref")).fill("Director named in the bank licence application."); await go.click(); await p.wait_for_timeout(3500); print(await toasts(p),p.url)
    AS=sql("select id from fp_assessments order by created_at desc limit 1"); st=lambda: sql(f"select status from fp_assessments where id='{AS}'"); print(AS,st())
    tab=lambda x: m.get_by_role("tab",name=x,exact=True).click()
    await p.goto(BASE+f"/fpa/assessments/{AS}"); await settle(p)
    if st()=="draft": await m.get_by_role("button",name=re.compile("Record declaration as received")).click(); await p.wait_for_timeout(2000)
    if st()=="submitted": await tab("Screening"); await p.wait_for_timeout(1200); await m.get_by_role("button",name=re.compile("^Run screening")).click(); await p.wait_for_timeout(8000); await p.reload(); await settle(p)
    if st()=="screening":
        await tab("Screening"); await p.wait_for_timeout(1500)
        for i in range(6):
            g=m.get_by_role("button",name="False positive",exact=True)
            if not await g.count(): break
            await g.first.click(); d=p.get_by_role("dialog"); await d.get_by_role("textbox").fill(R); await d.get_by_role("button",name="Confirm").click(); await expect(d).to_have_count(0); await p.wait_for_timeout(1500)
        _,s=await login(b,"fp-sup"); n=s.locator("main"); await s.goto(BASE+f"/fpa/assessments/{AS}"); await settle(s); await n.get_by_role("tab",name="Committee",exact=True).click(); await s.wait_for_timeout(1500)
        await n.get_by_role("combobox").first.click(); await s.get_by_role("option",name=re.compile("Bank Directors")).click(); await n.get_by_role("button",name=re.compile("^Assign")).first.click(); await s.wait_for_timeout(2500)
    print(st()); await p.reload(); await settle(p); await shot(p,"T04-04-A-awaiting-committee")
def rpc_(w,f,a): import api; return api.rpc(w,f,a)[0]
run(main)
