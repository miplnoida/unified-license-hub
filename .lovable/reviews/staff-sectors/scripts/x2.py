from cfg4 import *
from peek import settle
async def main(b):
    _,p=await login(b,"fp"); m=p.locator("main")
    if sql("select count(*) from fp_individuals")=="0":
        await p.goto(BASE+"/fpa/individuals"); await settle(p); await m.get_by_role("button",name="Add Individual").click(); d=p.get_by_role("dialog"); await expect(d).to_be_visible(); print("without a name:",await d.get_by_role("button",name="Register Individual").is_enabled())
        I=d.get_by_role("textbox"); await I.nth(0).fill("Helena Marquis"); await I.nth(1).fill("LC7204118"); await I.nth(2).fill("Saint Lucian"); await d.locator("input").nth(3).fill("1972-04-11"); await I.nth(4).fill("h.marquis@qa.olras.invalid"); await I.nth(5).fill("7584521361"); await I.nth(6).fill("14 Micoud Street, Castries")
        await d.get_by_role("button",name="Register Individual").click(); await p.wait_for_timeout(2500); print(await toasts(p)); await settle(p); print((await m.inner_text()).replace("\n"," | ")[300:700])
    await p.goto(BASE+"/fpa/initiation"); await settle(p); await m.get_by_role("button",name="Initiate").first.click(); d=p.get_by_role("dialog"); await expect(d).to_be_visible(); await p.wait_for_timeout(800); print((await d.inner_text()).replace("\n"," | ")[:700]); go=d.get_by_role("button",name=re.compile("^Initiate|^Start|^Create")).last; print("without an individual:",await go.is_enabled()); await shot(p,"T05-01-B-empty")
    await d.get_by_placeholder(re.compile("Type at least 2")).fill("Helena"); await p.wait_for_timeout(1500); await d.get_by_text("Helena Marquis").first.click(); await p.wait_for_timeout(500); print("without an application:",await go.is_enabled())
    await d.get_by_placeholder(re.compile("Type 2\\+")).fill("000006"); await p.wait_for_timeout(1800); print((await d.inner_text()).replace("\n"," | ")[:900]); await d.get_by_text(re.compile("APP-2026-000006")).first.click(); await p.wait_for_timeout(500)
    await d.get_by_placeholder(re.compile("Reason or ref")).fill("Director named in the bank licence application."); await shot(p,"T05-01-B-ready"); await go.click(); await p.wait_for_timeout(3500); print(await toasts(p),p.url); await settle(p); print((await m.inner_text()).replace("\n"," | ")[:900]); print(sql("select id,status,regulator_id from fp_assessments")); print(sql("select application_id,assessment_id from application_fp_links"))
run(main)
