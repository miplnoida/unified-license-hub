from lib import *
async def main(b):
    c,p=await login(b,"fin",True); await p.goto(BASE+"/payments"); await expect(p.get_by_text("APP-2026-000005").first).to_be_visible()
    await expect(p.get_by_role("row").filter(has_text="APP-2026-000005")).to_contain_text("Denise Philbert"); await shot(p,"FIN-list")
    s=p.get_by_placeholder(re.compile("search",re.I)).first; await s.fill("Camille"); await expect(p.get_by_role("row").filter(has_text="APP-2026-000003")).to_be_visible(); await expect(p.get_by_text("APP-2026-000005")).to_have_count(0)
    r=p.get_by_role("row").filter(has_text="APP-2026-000003"); await r.get_by_role("button").last.click(); await snap(p,900,"body") if False else None
    print(await p.get_by_role("menuitem").all_inner_texts(), await p.get_by_role("menuitem",name="View Application").get_attribute("data-disabled"))
    await p.keyboard.press("Escape"); pid=sql("select p.id from payments p join applications a on a.id=p.application_id where application_number='APP-2026-000005'")
    await p.goto(BASE+"/payments/"+pid); await expect(p.get_by_text("Denise Philbert")).to_be_visible(); await shot(p,"FIN-detail")
    aid=sql("select id from applications where application_number='APP-2026-000005'"); await p.goto(BASE+"/applications/"+aid); await ready(p); print((await p.locator("main").inner_text())[:300])
run(main)
