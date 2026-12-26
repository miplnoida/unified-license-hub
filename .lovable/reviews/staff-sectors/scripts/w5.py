from cfg4 import *
from peek import settle
async def main(b):
    _,p=await login(b,"admin"); m=p.locator("main"); await p.goto(BASE+"/settings/licensing-prerequisites"); await settle(p); await m.get_by_role('combobox',name='Working regulator').click(); await p.get_by_role('option',name='QA-B1 Regulator').click(); await settle(p)
    await m.get_by_role('button',name='Add setting').click(); d=p.get_by_role("dialog"); await expect(d).to_be_visible()
    for l,o in (("Prerequisite","Fit & Proper"),("Applies",re.compile("^Required")),("Sector","Banking"),("Sub-sector","Commercial Banking"),("Category","Commercial Bank Licence")):
        cb=d.get_by_role("combobox",name=l,exact=True); await expect(cb).to_be_enabled(); await cb.click(); x=p.get_by_role("option"); print(l,await x.all_inner_texts()); await p.get_by_role("option",name=o).first.click(); await p.wait_for_timeout(400)
    await d.get_by_role("textbox",name="Notes").fill("Directors and chief executive of a commercial bank must pass a Fit & Proper check."); await d.get_by_role("textbox",name="Reason for this change").fill("Board decision on commercial bank licences")
    await d.get_by_role("button",name="Add setting").click(); await p.wait_for_timeout(2500); print(await toasts(p)); await shot(p,"T04-04-A-fp-required"); print((await m.inner_text()).replace("\n"," | ")[600:1300])
run(main)
