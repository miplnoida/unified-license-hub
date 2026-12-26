from cfg4 import *
from peek import settle
async def main(b):
    _,p=await login(b,"admin"); m=p.locator("main")
    if "esc" in sys.argv:
        reg=await openwf(p,"Banking Licence Approval"); await settle(p); print((await reg.inner_text()).replace("\n"," | ")[:900])
        h=reg.get_by_label("Escalate after").first
        if not await h.count(): print([x for x in await reg.get_by_role("button").all_inner_texts()])
        await h.fill("4"); await h.press("Enter"); await p.wait_for_timeout(1200)
        row=reg.get_by_text("Escalation recipient",exact=True).first.locator("xpath=.."); await row.get_by_role("combobox").click(); L=await p.get_by_role("option").all_inner_texts(); print("recipients",L); await p.get_by_role("option",name="Licensing Supervisor",exact=True).click(); await p.wait_for_timeout(1500); print(await toasts(p)); await row.scroll_into_view_if_needed(); await shot(p,"T01-05-A-escalation")
        pb=m.get_by_role("button",name=re.compile("Publish")).first; print("publish:",await pb.is_enabled(),await pb.inner_text()); await pb.click(); await p.wait_for_timeout(1200); d=p.get_by_role("dialog").or_(p.get_by_role("alertdialog")); print((await d.first.inner_text())[:500])
        if await d.first.get_by_role("textbox").count(): await d.first.get_by_role("textbox").first.fill("Escalation of overdue officer reviews")
        await d.first.get_by_role("button",name=re.compile("Publish")).last.click(); await p.wait_for_timeout(3000); print(await toasts(p)); await shot(p,"T01-05-A-published")
        print(sql("select version_number,is_current,(snapshot->'steps'->0->>'escalation_after_hours') from approval_workflow_versions where workflow_id='4e90a6da-aa4e-4514-8d59-95d06ab61c56' order by 1")) 
run(main)
