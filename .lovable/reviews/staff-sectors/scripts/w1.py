from cfg4 import *
from peek import settle
async def main(b):
    _,p=await login(b,"admin"); m=p.locator("main"); a=sys.argv
    async def pick(sc,ph,opt): await sc.get_by_role("combobox").filter(has_text=ph).first.click(); o=p.get_by_role("option",name=opt); print(ph,(await p.get_by_role("option").all_inner_texts())[:14]); await o.first.click()
    if "sup" in a:
        await p.goto(BASE+"/admin/operating-structure"); await p.get_by_role("tab",name="Sector Coverage",exact=True).click(); await settle(p); print(await p.get_by_role("tab").all_inner_texts()); await p.get_by_role("tab",name=re.compile("Entit|Institution")).last.click(); await settle(p)
        await m.get_by_role("button",name="Assign supervision").click(); d=p.get_by_role("dialog"); await expect(d).to_be_visible()
        await d.get_by_role("button",name="Assign",exact=True).click(); await p.wait_for_timeout(800); print("empty form:",await toasts(p))
        await pick(d,"Select an entity","Laborie Savings Bank Ltd"); await pick(d,"Select a function",re.compile("^Prudential")); await pick(d,"Select the regulator","Saint Lucia Financial"); await d.locator("button[role=combobox]").nth(4).click(); L=await p.get_by_role("option").all_inner_texts(); print("lead for the other regulator",L); await (p.get_by_role("option").first).click(); await d.locator("textarea").fill("Supervision of the bank after licensing."); await d.get_by_role("button",name="Assign",exact=True).click(); await p.wait_for_timeout(2500); print("wrong regulator:",await toasts(p)); await shot(p,"T01-01-A-wrong-regulator")
        await d.locator("button[role=combobox]").nth(2).click(); await p.get_by_role("option",name="QA-B1 Regulator").first.click(); await d.locator("button[role=combobox]").nth(4).click(); L=await p.get_by_role("option").all_inner_texts(); print("lead offered",L); await p.get_by_role("option",name=os.environ.get("LEAD","Marcus")).first.click(); await d.get_by_role("button",name="Assign",exact=True).click(); await p.wait_for_timeout(2500); print("assign:",await toasts(p)); await p.reload(); await p.get_by_role("tab",name="Sector Coverage",exact=True).click(); await settle(p); await p.get_by_role("tab",name=re.compile("Entit|Institution")).last.click(); await settle(p); print((await m.inner_text()).replace("\n"," | ")[-900:]); await shot(p,"T01-01-A-assigned")
run(main)
