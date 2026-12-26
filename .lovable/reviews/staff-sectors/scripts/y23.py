from cfg4 import *
from peek import settle
import api
async def main(b):
    _,p=await login(b,"corr"); m=p.locator("main")
    if sql("select count(*) from correspondence_threads where subject like 'Late submission%'")=="0":
        await p.goto(BASE+"/correspondence/inbox"); await settle(p); await m.get_by_role("button",name="Capture correspondence").click(); d=p.get_by_role("dialog"); await expect(d).to_be_visible(); go=d.get_by_role("button",name="Capture & auto-route")
        if await go.is_enabled(): await go.click(); await p.wait_for_timeout(700); print("empty form:",await toasts(p),[t for t in await d.locator(".text-destructive,[role=alert]").all_inner_texts() if len(t)>2])
        await d.get_by_placeholder("Full name").fill("Marlon Hippolyte"); await d.get_by_placeholder("name@example.com").fill("m1415-institution-a@qa.olras.invalid"); await d.get_by_placeholder("Search entity…").fill("Soufriere"); await p.wait_for_timeout(1200); await d.get_by_role("combobox",name=re.compile("Link to licensee")).click(); print("institutions:",await p.get_by_role("option").all_inner_texts()); await p.get_by_role("option",name=re.compile("Soufriere")).first.click()
        await d.get_by_placeholder("Brief subject line").fill("Late submission of the December liquidity schedule"); await d.get_by_placeholder(re.compile("Transcribe")).fill("We request guidance on the late schedule."); await go.click(); await p.wait_for_timeout(3000); print(await toasts(p),p.url)
    T=sql("select id from correspondence_threads where subject like 'Late submission%'"); await p.goto(BASE+f"/correspondence/{T}"); await settle(p); print(p.url,(await m.inner_text()).replace("\n"," | ")[:1800]); await ctl(p); print(sql(f"select reference,thread_state,assigned_officer_id,response_due_at,licensee_id,regulator_id,is_entity_facing from correspondence_threads where id='{T}'"))
run(main)
